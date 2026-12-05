// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../plasma/applets/org.kde.windowsmodern.systemtray/contents/ui/js/funcs.js" as Funcs
import "../../plasma/applets/org.kde.windowsmodern.systemtray/contents/ui/lib" as Lib

Item {
    width: 360
    height: 100
    Lib.Slider {
        id: brightness
        width: parent.width
        height: 36
        reserveDetailsSpace: true
        iconSource: "brightness-high-symbolic"
        value: 35
        onMoved: v => value = v
    }
    Lib.Slider {
        id: volume
        y: 48
        width: parent.width
        height: 36
        reserveDetailsSpace: true
        showArrow: true
        soundOutputDetails: true
        iconClickable: true
        iconAccessibleName: "Mute"
        iconSource: "audio-volume-high-symbolic"
        value: 35
        onMoved: v => value = v
    }
    SignalSpy { id: iconClicks; target: volume; signalName: "iconClicked" }
    TestCase {
        name: "InputMethodAndSlider"
        when: windowShown
        function test_languageLabels() {
            compare(Funcs.inputMethodLabel("Fcitx", "fcitx-rime", "中州韵"), "中");
            compare(Funcs.inputMethodLabel("Fcitx", "fcitx_rime_latin", "中州韵"), "英");
            compare(Funcs.inputMethodLabel("Fcitx", "fcitx_rime_latin_upper", "中州韵"), "英");
            compare(Funcs.inputMethodLabel("Fcitx", "fcitx-rime-latin-symbolic", "Rime"), "英");
            compare(Funcs.inputMethodLabel("Fcitx", "fcitx_rime_disable", "中州韵"), "");
            compare(Funcs.inputMethodLabel("Fcitx", "", "中州韻"), "");
            compare(Funcs.inputMethodLabel("Fcitx", "", "Keyboard - English (US)"), "");
            compare(Funcs.inputMethodLabel("Fcitx", "input-keyboard", "中州韵"), "");
            compare(Funcs.inputMethodLabel("Fcitx", "input-keyboard", "Keyboard - English (US)"), "英");
            compare(Funcs.inputMethodLabel("Fcitx", "input-keyboard", "Keyboard - Japanese"), "");
            compare(Funcs.inputMethodLabel("Other", "fcitx-rime", "中文"), "");
        }
        function test_brightnessDisplaySelection() {
            compare(Funcs.brightnessDisplayIndex([], true), -1);
            compare(Funcs.brightnessDisplayIndex([false], true), 0);
            compare(Funcs.brightnessDisplayIndex([true, false], true), 0);
            compare(Funcs.brightnessDisplayIndex([true, false], false), 1);
            compare(Funcs.brightnessDisplayIndex([true, false, false], false), -1);
            compare(Funcs.brightnessDisplayIndex([false, false], true), -1);
            compare(Funcs.brightnessDisplayIndex([true, true], true), -1);
            compare(Funcs.brightnessDisplayIndex([true, false], null), -1);
            compare(Funcs.brightnessDisplayIndex([true, undefined], true), -1);
            verify(Funcs.isInternalConnectorName("eDP-2"));
            verify(Funcs.isInternalConnectorName("LVDS2"));
            verify(Funcs.isInternalConnectorName("DSI-3"));
            verify(!Funcs.isInternalConnectorName("DP-1"));
        }

        function test_equalTracks() {
            const a = findChild(brightness, "wmFluentSliderTrack");
            const b = findChild(volume, "wmFluentSliderTrack");
            verify(a !== null && b !== null);
            tryVerify(() => a.width > 0 && b.width > 0);
            compare(a.x, b.x);
            compare(a.width, b.width);
            compare(a.background.width, b.background.width);
            verify(a.background.width >= brightness.width * 0.66);
            verify(a.height >= 34 && b.height >= 34);
        }

        function test_symmetricHomeRowGeometry() {
            const rows = [brightness, volume];
            try {
                for (const factor of [0.75, 1, 1.25, 1.5, 2]) {
                    for (const row of rows) {
                        row.controlScale = factor;
                        row.iconSize = Math.round(20 * factor);
                        const leading = findChild(row, "wmFluentSliderLeadingSlot");
                        const groove = findChild(row, "wmFluentSliderGroove");
                        const details = findChild(row, "wmFluentSliderDetailsSlot");
                        verify(leading && groove && details);
                        const inset = row.alignedSideWidth + row.thumbExtent / 2;
                        tryVerify(() => {
                            const left = groove.mapToItem(row, 0, 0).x;
                            const right = row.width - left - groove.width;
                            return Math.abs(left - inset) <= 1 && Math.abs(right - inset) <= 1
                                && Math.abs(leading.mapToItem(row, 0, 0).x) <= 1
                                && Math.abs(details.mapToItem(row, details.width, 0).x - row.width) <= 1;
                        });
                    }
                    const a = findChild(brightness, "wmFluentSliderGroove");
                    const b = findChild(volume, "wmFluentSliderGroove");
                    compare(a.width, b.width);
                    compare(a.mapToItem(brightness, 0, 0).x, b.mapToItem(volume, 0, 0).x);
                }
                verify(!findChild(brightness, "wmFluentSliderDetailsSlot").enabled);
            } finally {
                for (const row of rows) {
                    row.controlScale = 1;
                    row.iconSize = 20;
                }
            }
        }

        function test_soundOutputGlyphUsesNativeImportOnly() {
            const nativeGlyph = findChild(volume, "wmNativeSoundOutputGlyph");
            verify(nativeGlyph !== null);
            compare(nativeGlyph.visible, String(volume.nativeSoundOutputAsset).length > 0);
            compare(findChild(volume, "wmFallbackSoundOutputGlyph"), null);
        }

        function test_sliderWithoutLeadingIcon() {
            const track = findChild(brightness, "wmFluentSliderTrack");
            const oldIcon = brightness.iconSource;
            const before = track.width;
            brightness.iconSource = "";
            tryVerify(() => track.width > before);
            brightness.iconSource = oldIcon;
            tryCompare(track, "width", before);
        }

        function test_thumbStateGeometry() {
            const control = findChild(volume, "wmFluentSliderTrack");
            const thumb = findChild(volume, "wmFluentSliderThumb");
            const inner = findChild(volume, "wmFluentSliderInnerThumb");
            verify(control && thumb && inner);
            volume.value = 35;
            tryCompare(control, "value", 35);
            try {
                mouseMove(control, Math.round(control.width * 0.9), 1);
                tryCompare(inner, "width", 12);
                mouseMove(thumb, thumb.width / 2, thumb.height / 2);
                tryCompare(inner, "width", 14);
                mousePress(thumb, thumb.width / 2, thumb.height / 2);
                tryCompare(control, "pressed", true);
                tryCompare(inner, "width", 10);
                mouseRelease(thumb, thumb.width / 2, thumb.height / 2);
                volume.trackEnabled = false;
                tryCompare(inner, "width", 14);
                compare(thumb.width, volume.thumbExtent);
            } finally {
                volume.trackEnabled = true;
            }
        }

        function test_unavailableVolumeTrackKeepsDetails() {
            const control = findChild(volume, "wmFluentSliderTrack");
            const details = findChild(volume, "wmFluentSliderDetailsSlot");
            volume.value = 35;
            tryCompare(control, "value", 35);
            try {
                volume.trackEnabled = false;
                tryCompare(control, "enabled", false);
                verify(volume.visible && details.visible && details.enabled);
                mouseClick(control, Math.round(control.width * 0.8), Math.round(control.height / 2));
                mouseWheel(control, Math.round(control.width / 2), Math.round(control.height / 2), 0, 120);
                compare(volume.value, 35);
            } finally {
                volume.trackEnabled = true;
            }
            tryCompare(control, "enabled", true);
            mouseClick(control, Math.round(control.width * 0.8), Math.round(control.height / 2));
            tryVerify(() => volume.value >= 70);
        }

        function test_leadingActionKeyboard() {
            const slot = findChild(volume, "wmFluentSliderLeadingSlot");
            const passive = findChild(brightness, "wmFluentSliderLeadingSlot");
            verify(slot && passive);
            verify(slot.activeFocusOnTab);
            verify(!passive.activeFocusOnTab);
            iconClicks.clear();
            try {
                slot.forceActiveFocus();
                tryCompare(slot, "activeFocus", true);
                keyClick(Qt.Key_Space);
                compare(iconClicks.count, 1);
                keyClick(Qt.Key_Return);
                compare(iconClicks.count, 2);
                volume.iconClickable = false;
                tryCompare(slot, "activeFocusOnTab", false);
                keyClick(Qt.Key_Space);
                compare(iconClicks.count, 2);
            } finally {
                volume.iconClickable = true;
            }
        }

        function test_fractionalWheelAndBounds() {
            const control = findChild(volume, "wmFluentSliderTrack");
            volume.resetWheelInput();
            volume.value = 35;
            tryCompare(control, "value", 35);
            try {
                volume.handleWheel(0, 30, 0, 0);
                volume.handleWheel(0, 30, 0, 0);
                compare(volume.value, 35);
                volume.handleWheel(0, 60, 0, 0);
                compare(volume.value, 36);
                volume.handleWheel(0, 240, 0, 0);
                compare(volume.value, 38);
                volume.handleWheel(0, -60, 0, 0);
                volume.handleWheel(0, 120, 0, 0);
                compare(volume.value, 39);
                volume.handleWheel(120, 30, 0, 0);
                compare(volume.value, 39);

                const half = volume.wheelPixelThreshold / 2;
                volume.handleWheel(0, 120, 0, half);
                compare(volume.value, 39);
                volume.handleWheel(0, 120, 0, half);
                compare(volume.value, 40);
                volume.handleWheel(0, 60, 0, 0);
                volume.trackEnabled = false;
                volume.handleWheel(0, 120, 0, 0);
                compare(volume.value, 40);
                volume.trackEnabled = true;
                volume.handleWheel(0, 60, 0, 0);
                compare(volume.value, 40);
                volume.resetWheelInput();
                volume.value = 99;
                tryCompare(control, "value", 99);
                volume.handleWheel(0, 360, 0, 0);
                compare(volume.value, 100);
                volume.handleWheel(0, -240, 0, 0);
                compare(volume.value, 98);
            } finally {
                volume.trackEnabled = true;
                volume.resetWheelInput();
            }
        }

        function test_realPointerAndWheel_data() {
            return [{tag: "brightness", row: brightness}, {tag: "volume", row: volume}];
        }

        function test_realPointerAndWheel(data) {
            const row = data.row;
            row.value = 35;
            const control = findChild(row, "wmFluentSliderTrack");
            tryCompare(control, "value", 35);
            const y = Math.round(control.height / 2);
            mousePress(control, Math.round(control.width * 0.35), y);
            tryCompare(control, "pressed", true);
            mouseMove(control, Math.round(control.width * 0.82), y, 80);
            tryVerify(() => row.value >= 75);
            // A late reply with the pre-drag backend value must not move
            // the live pointer-controlled thumb backwards.
            const draggedValue = control.value;
            row.value = 35;
            wait(30);
            compare(control.value, draggedValue);
            row.value = draggedValue;
            mouseRelease(control, Math.round(control.width * 0.82), y);
            tryCompare(control, "pressed", false);
            mouseClick(control, Math.round(control.width * 0.20), y);
            tryVerify(() => row.value <= 28);
            const before = row.value;
            mouseWheel(control, Math.round(control.width / 2), y, 0, 120);
            tryVerify(() => row.value > before);
        }
    }
}
