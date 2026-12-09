// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../lib" as Lib
import "../../js/trayMetrics.js" as TrayMetrics

AudioDeviceSection {
    id: section

    property var models
    property color shellAccent: Kirigami.Theme.focusColor.a > 0 ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor

    headerTitle: i18n("Input Device")
    deviceAvailable: models.sourceAvailable
    activeIconSource: models.sourceAvailable && !models.source.muted
        ? "microphone-sensitivity-high-symbolic" : "microphone-sensitivity-muted-symbolic"
    activeLabel: models.sourceAvailable ? models.source.description : i18n("No input device")
    deviceModel: models.sourceFilterModel
    iconForModel: m => m.Muted ? "microphone-sensitivity-muted-symbolic" : "microphone-sensitivity-high-symbolic"
    onDeviceSelected: device => {
        if (models.setDefaultSource(device))
            section.expanded = false;
    }

    Lib.Slider {
        objectName: "wmInputVolumeSlider"
        Layout.fillWidth: true
        Layout.leftMargin: TrayMetrics.detailRowOuterInset + TrayMetrics.compactRowContentInset
        Layout.rightMargin: TrayMetrics.detailRowOuterInset + TrayMetrics.compactRowContentInset
        Layout.topMargin: 4
        visible: section.models.sourceAvailable
        shellAccent: section.shellAccent
        readonly property int maxVol: section.models.sourceAvailable && section.models.source.canRaiseVolume ? 98304 : 65536
        iconSource: section.models.sourceAvailable && !section.models.source.muted
            ? "microphone-sensitivity-high-symbolic" : "microphone-sensitivity-muted-symbolic"
        iconClickable: section.models.sourceAvailable
        iconAccessibleName: section.models.sourceAvailable && section.models.source.muted
            ? i18n("Unmute") : i18n("Mute")
        sliderAccessibleName: i18n("Microphone volume")
        trackEnabled: section.models.sourceAvailable
        from: 0
        to: maxVol
        value: section.models.sourceAvailable ? section.models.source.volume : 0
        stepSize: Math.round(maxVol / 100)
        onIconClicked: {
            if (section.models.sourceAvailable)
                section.models.source.muted = !section.models.source.muted;
        }
        onMoved: v => {
            if (!section.models.sourceAvailable) return;
            section.models.source.volume = v;
            section.models.source.muted = v === 0;
        }
    }
}
