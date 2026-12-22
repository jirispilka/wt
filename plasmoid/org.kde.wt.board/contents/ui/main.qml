/*
 * wt board — renders one JSON "card" from a command, themed by Plasma.
 *
 * The command prints:
 *   { "title": str, "subtitle": str, "url": str,
 *     "badge": {"text": str, "level": lvl} }
 *
 *   lvl: ok | warn | error | dim | normal  — resolved to theme colors here,
 *   never hardcoded, so the widget follows the Plasma color scheme.
 *   Clicking the card opens url.
 *
 * Producer: `wt-status <worktree>`.
 */
import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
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
    preferredRepresentation: fullRepresentation

    function levelColor(level) {
        switch (level) {
        case "ok":     return Kirigami.Theme.positiveTextColor
        case "warn":   return Kirigami.Theme.neutralTextColor
        case "error":  return Kirigami.Theme.negativeTextColor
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
