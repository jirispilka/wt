/*
 * wt board — renders one JSON "card" from a command, themed by Plasma.
 *
 * The command prints:
 *   { "title": str, "subtitle": str, "url": str,
 *     "branch": str, "number": str, "reviews": str,
 *     "badge": {"text": str, "short": str, "level": lvl} }
 *
 *   On a desktop: a card with title, subtitle and badge.
 *   In a panel: the branch, and number and short badge under it;
 *   everyone's review is in the tooltip.
 *
 *   lvl: ok | warn | error | info | dim | normal  — resolved to theme colors here,
 *   never hardcoded, so the widget follows the Plasma color scheme.
 *   Clicking the card opens url.
 *
 * Producer: `wt-status <worktree>` for a card, `wt-status current` for a panel.
 */
import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.activities as Activities
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: widget

    property var card: ({ title: "", subtitle: "" })
    property string err: ""

    readonly property string command: plasmoid.configuration.command || ""

    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                    || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation

    toolTipMainText: card.title || ""
    toolTipSubText: [card.branch !== card.title ? card.branch : "", card.subtitle,
                      card.badge ? card.badge.text : "", card.reviews]
                    .filter(t => !!t).join("\n")

    // A panel outlives the activity it shows: name the new one at once, its PR
    // follows when the command returns.
    Activities.ActivityInfo {
        activityId: ":current"
        onNameChanged: {
            if (!widget.inPanel)
                return
            widget.card = { title: name, branch: name.replace(/^[^:]+: /, "") }
            runner.run(widget.command)
        }
    }

    function levelColor(level) {
        switch (level) {
        case "ok":     return Kirigami.Theme.positiveTextColor
        case "warn":   return Kirigami.Theme.neutralTextColor
        case "error":  return Kirigami.Theme.negativeTextColor
        case "info":   return Kirigami.Theme.linkColor
        case "dim":    return Kirigami.Theme.disabledTextColor
        default:       return Kirigami.Theme.textColor
        }
    }

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (data["exit code"] !== 0) {
                widget.err = (data["stderr"] || "").split("\n")[0] || "command failed"
                return
            }
            try {
                widget.card = JSON.parse(data["stdout"])
                widget.err = ""
            } catch (e) {
                widget.err = "unreadable output"
            }
        }
        function run(cmd) {
            if (cmd)
                connectSource(cmd)
        }
    }

    Timer {
        interval: Math.max(1000, plasmoid.configuration.interval)
        running: widget.command !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: runner.run(widget.command)
    }

    compactRepresentation: MouseArea {
        id: compact

        // Fixed, or every activity switch would resize the task bar next to it.
        Layout.minimumWidth: plasmoid.configuration.panelWidth
        Layout.preferredWidth: plasmoid.configuration.panelWidth
        Layout.maximumWidth: plasmoid.configuration.panelWidth
        cursorShape: widget.card.url ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (widget.card.url) Qt.openUrlExternally(widget.card.url)

        // Two lines have to fit the height a panel leaves its widgets (28px here).
        readonly property font lineFont: Qt.font({
            family: Kirigami.Theme.defaultFont.family,
            pixelSize: Math.max(8, Math.round(Math.min(height * 0.39, Kirigami.Units.gridUnit * 0.7)))
        })

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.smallSpacing
            anchors.rightMargin: Kirigami.Units.smallSpacing
            spacing: 0

            PlasmaComponents.Label {
                text: widget.err || widget.card.branch || ""
                font: compact.lineFont
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            RowLayout {
                visible: numberLabel.text !== "" || badgeText.text !== ""
                spacing: Kirigami.Units.smallSpacing
                PlasmaComponents.Label {
                    id: numberLabel
                    text: widget.card.number || ""
                    visible: text !== ""
                    font: compact.lineFont
                    color: Kirigami.Theme.disabledTextColor
                }
                PlasmaComponents.Label {
                    id: badgeText
                    text: widget.card.badge ? widget.card.badge.short || widget.card.badge.text : ""
                    font: compact.lineFont
                    color: widget.levelColor(widget.card.badge ? widget.card.badge.level : "normal")
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
    }

    fullRepresentation: Item {
        id: rep

        readonly property int pad: Kirigami.Units.largeSpacing

        implicitWidth: header.implicitWidth + pad * 2
        implicitHeight: header.implicitHeight + pad * 2
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14
        Layout.minimumHeight: Kirigami.Units.gridUnit * 4

        HoverHandler {
            enabled: !!widget.card.url
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            enabled: !!widget.card.url
            onTapped: Qt.openUrlExternally(widget.card.url)
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: rep.pad
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                id: header
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                ColumnLayout {
                    spacing: 0
                    Layout.fillWidth: true
                    Kirigami.Heading {
                        level: 4
                        text: widget.card.title || ""
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    PlasmaComponents.Label {
                        text: widget.card.subtitle || ""
                        visible: text !== ""
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    id: badge
                    visible: !!widget.card.badge && !!widget.card.badge.text
                    radius: height / 2
                    color: Qt.rgba(badgeColor.r, badgeColor.g, badgeColor.b, 0.18)
                    border.width: 1
                    border.color: Qt.rgba(badgeColor.r, badgeColor.g, badgeColor.b, 0.5)
                    implicitWidth: badgeLabel.implicitWidth + Kirigami.Units.largeSpacing
                    implicitHeight: badgeLabel.implicitHeight + Kirigami.Units.smallSpacing

                    readonly property color badgeColor: widget.levelColor(
                        widget.card.badge ? widget.card.badge.level : "normal")

                    PlasmaComponents.Label {
                        id: badgeLabel
                        anchors.centerIn: parent
                        text: widget.card.badge ? widget.card.badge.text : ""
                        color: badge.badgeColor
                    }
                }
            }

            PlasmaComponents.Label {
                visible: widget.err !== ""
                Layout.fillWidth: true
                text: widget.err
                color: Kirigami.Theme.negativeTextColor
                font: Kirigami.Theme.smallFont
                elide: Text.ElideRight
            }
        }
    }
}
