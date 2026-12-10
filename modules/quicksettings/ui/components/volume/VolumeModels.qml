import QtQuick
import org.kde.plasma.private.volume as Vol

QtObject {
    id: root

    readonly property var outputSink: OutputSink {}
    readonly property var sink: outputSink.sink
    readonly property bool sinkAvailable: outputSink.available

    readonly property var sinkFilterModel: Vol.PulseObjectFilterModel {
        sourceModel: root.outputSink.devices
        filterOutInactiveDevices: true
    }

    readonly property var sinkInputFilterModel: Vol.PulseObjectFilterModel {
        sourceModel: Vol.SinkInputModel {}
        filters: [
            {
                role: "VirtualStream",
                value: false
            },
            {
                role: "Name",
                value: function (name) {
                    return String(name || "").indexOf("speech-dispatcher") !== 0;
                }
            }
        ]
    }

    readonly property var source: Vol.PreferredDevice.source
    readonly property bool sourceAvailable: source && !(source.name === "auto_null")

    readonly property var sourceFilterModel: Vol.PulseObjectFilterModel {
        sourceModel: Vol.SourceModel {}
        filterOutInactiveDevices: true
    }

    readonly property var volumeGlobalConfig: Vol.GlobalConfig {
        id: volumeGlobalConfig
    }
    readonly property var feedback: Vol.VolumeFeedback {}

    function playFeedback(sinkIndex) {
        if (volumeGlobalConfig.audioFeedback ?? true)
            feedback.play(sinkIndex);
    }

    function setDefaultSink(pulseObject) {
        if (!pulseObject || pulseObject.name === "auto_null") return false;
        pulseObject.default = true;
        return true;
    }

    function setDefaultSource(pulseObject) {
        if (!pulseObject || pulseObject.name === "auto_null") return false;
        pulseObject.default = true;
        return true;
    }
}
