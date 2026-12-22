import QtQuick
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    property alias cfg_command: commandField.text
    property alias cfg_interval: intervalBox.value
    property alias cfg_panelWidth: widthBox.value

    QQC.TextField {
        id: commandField
        Kirigami.FormData.label: i18n("Command:")
        placeholderText: "wt-status <worktree>"
    }

    QQC.SpinBox {
        id: intervalBox
        Kirigami.FormData.label: i18n("Refresh (ms):")
        from: 1000
        to: 600000
        stepSize: 1000
    }

    QQC.SpinBox {
        id: widthBox
        Kirigami.FormData.label: i18n("Width in a panel (px):")
        from: 100
        to: 1000
        stepSize: 20
    }

    QQC.Label {
        Kirigami.FormData.label: ""
        text: i18n("The command must print one JSON card:\ntitle, subtitle, url, branch, number, badge.")
        opacity: 0.7
        wrapMode: Text.WordWrap
    }
}
