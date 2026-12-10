// Live network and battery status on the idle lock screen (26H2 LockApp).
import QtQuick

Row {
    spacing: 8

    Loader {
        source: "NetworkStatusIcon.qml"
        visible: status === Loader.Ready
        anchors.verticalCenter: parent.verticalCenter
    }

    Loader {
        source: "BatteryStatusIcon.qml"
        visible: status === Loader.Ready && item && item.available
        anchors.verticalCenter: parent.verticalCenter
    }
}
