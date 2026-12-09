// SPDX-License-Identifier: GPL-3.0-or-later
import "../../js/funcs.js" as Funcs

AudioDeviceSection {
    id: section

    property var models

    headerTitle: i18n("Output Device")
    deviceAvailable: models.sinkAvailable
    activeIconSource: Funcs.volIconName(
        models.sinkAvailable ? models.sink.volume : 0,
        models.sinkAvailable ? models.sink.muted : true,
        models.sinkAvailable
    )
    activeLabel: models.sinkAvailable ? models.sink.description : i18n("No output device")
    deviceModel: models.sinkFilterModel
    iconForModel: m => Funcs.volIconName(m.Volume, m.Muted)
    onDeviceSelected: device => {
        if (models.setDefaultSink(device)) {
            models.playFeedback(device.index);
            section.expanded = false;
        }
    }
}
