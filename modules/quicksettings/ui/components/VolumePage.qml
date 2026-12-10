import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kcmutils
import "../lib" as Lib
import "../js/colorType.js" as ColorType
import "../js/trayMetrics.js" as TrayMetrics
import "volume" as Volume

Lib.Page {
    id: page

    title: i18n("Volume")
    contentFillsHeight: false

    footer: Lib.MoreSettingsLink {
        text: i18n("More volume settings")
        onClicked: KCMLauncher.openSystemSettings("kcm_pulseaudio")
    }

    Volume.VolumeModels {
        id: models
    }

    Volume.OutputDeviceSection {
        Layout.fillWidth: true
        models: models
        expanded: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: TrayMetrics.compactRowContentInset
        Layout.rightMargin: TrayMetrics.compactRowContentInset
        Layout.topMargin: 8
        Layout.bottomMargin: 4
        height: 1
        color: ColorType.divider(ColorType.isDark(Kirigami.Theme.backgroundColor))
    }

    Lib.SectionHeader {
        text: i18n("Volume mixer")
    }

    Volume.VolumeMixerSection {
        Layout.fillWidth: true
        models: models
        shellAccent: page.shellAccent
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        Layout.leftMargin: TrayMetrics.compactRowContentInset
        Layout.rightMargin: TrayMetrics.compactRowContentInset
        Layout.topMargin: 6
        Layout.bottomMargin: 6
        text: i18n("No applications playing audio")
        textFormat: Text.PlainText
        color: Kirigami.Theme.textColor
        opacity: 0.72
        font.pixelSize: 12
        visible: models.sinkInputFilterModel.count === 0
        horizontalAlignment: Text.AlignHCenter
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: TrayMetrics.compactRowContentInset
        Layout.rightMargin: TrayMetrics.compactRowContentInset
        Layout.topMargin: 8
        Layout.bottomMargin: 4
        height: 1
        color: ColorType.divider(ColorType.isDark(Kirigami.Theme.backgroundColor))
        visible: models.sourceAvailable
    }

    Volume.InputDeviceSection {
        Layout.fillWidth: true
        visible: models.sourceAvailable
        models: models
        shellAccent: page.shellAccent
    }
}
