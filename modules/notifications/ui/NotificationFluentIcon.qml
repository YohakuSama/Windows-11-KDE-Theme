/*
    SPDX-FileCopyrightText: 2026 Windows Modern contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import org.kde.kirigami as Kirigami
import "nativeAssetCache.js" as NativeAssets

Item {
    id: root
    property string glyph: "more"
    property color color: Kirigami.Theme.textColor
    implicitWidth: 14
    implicitHeight: 14

    readonly property string mappedRole: {
        switch (glyph) {
        case "more": return "view-more-symbolic";
        case "close": return "dialog-cancel-symbolic";
        case "chevron-down": return "go-down-symbolic";
        case "chevron-up": return "go-up-symbolic";
        case "prohibit": return "action-unavailable-symbolic";
        case "settings": return "configure-symbolic";
        case "priority": return "emblem-important-symbolic";
        case "send": return "document-send-symbolic";
        default: return glyph;
        }
    }

    readonly property string nativeSource: NativeAssets.resolveDirectRole(
        root.mappedRole,
        rel => StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile),
        ["actions", "status"])

    Kirigami.Icon {
        id: nativeIcon
        anchors.fill: parent
        source: root.nativeSource
        fallback: ""
        // Keep the loader alive while waiting for the native SVG. A hidden
        // item may otherwise never acquire a painted size in the scene graph.
        readonly property bool readyForDisplay: root.nativeSource.length > 0 && valid
            && status === Kirigami.Icon.Ready
            && paintedWidth > 0 && paintedHeight > 0
        visible: root.nativeSource.length > 0
        opacity: readyForDisplay ? 1 : 0
        isMask: true
        color: root.color
        roundToIconSize: false
        animated: false
    }

    // Allocate the 2D Canvas fallback only when the native SVG asset is genuinely absent.
    Loader {
        anchors.fill: parent
        active: root.nativeSource.length === 0
        visible: active && !nativeIcon.readyForDisplay
        sourceComponent: Canvas {
            id: vectorFallback
            renderTarget: Canvas.Image
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            Connections {
                target: root
                function onGlyphChanged() { vectorFallback.requestPaint(); }
                function onColorChanged() { vectorFallback.requestPaint(); }
            }
            onPaint: {
                const ctx = getContext("2d");
                const w = width;
                const h = height;
                ctx.reset();
                if (w <= 0 || h <= 0) return;
                const stroke = Math.max(1.15, Math.min(w, h) * 0.085);
                const c = root.color.toString();
                ctx.strokeStyle = c;
                ctx.fillStyle = c;
                ctx.lineWidth = stroke;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";

                if (root.glyph === "more") {
                    const r = Math.max(1.1, Math.min(w, h) * 0.085);
                    const cy = h * 0.5;
                    const step = w * 0.27;
                    for (const dx of [-step, 0, step]) {
                        ctx.beginPath();
                        ctx.arc(w * 0.5 + dx, cy, r, 0, Math.PI * 2);
                        ctx.fill();
                    }
                } else if (root.glyph === "close") {
                    const m = w * 0.24;
                    ctx.beginPath();
                    ctx.moveTo(m, m);
                    ctx.lineTo(w - m, h - m);
                    ctx.moveTo(w - m, m);
                    ctx.lineTo(m, h - m);
                    ctx.stroke();
                } else if (root.glyph === "chevron-down") {
                    ctx.beginPath();
                    ctx.moveTo(w * 0.22, h * 0.36);
                    ctx.lineTo(w * 0.50, h * 0.65);
                    ctx.lineTo(w * 0.78, h * 0.36);
                    ctx.stroke();
                } else if (root.glyph === "chevron-up") {
                    ctx.beginPath();
                    ctx.moveTo(w * 0.22, h * 0.64);
                    ctx.lineTo(w * 0.50, h * 0.35);
                    ctx.lineTo(w * 0.78, h * 0.64);
                    ctx.stroke();
                } else if (root.glyph === "prohibit") {
                    const cx = w * 0.5;
                    const cy = h * 0.5;
                    const r = Math.min(w, h) * 0.38;
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.stroke();
                    const d = r * 0.7071;
                    ctx.beginPath();
                    ctx.moveTo(cx - d, cy - d);
                    ctx.lineTo(cx + d, cy + d);
                    ctx.stroke();
                } else if (root.glyph === "settings") {
                    const cx = w * 0.5;
                    const cy = h * 0.5;
                    const outer = Math.min(w, h) * 0.38;
                    const inner = Math.min(w, h) * 0.16;
                    ctx.beginPath();
                    ctx.arc(cx, cy, inner, 0, Math.PI * 2);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.arc(cx, cy, outer * 0.76, 0, Math.PI * 2);
                    ctx.stroke();
                    for (let i = 0; i < 8; ++i) {
                        const a = (Math.PI * 0.25) * i;
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(a) * outer * 0.72, cy + Math.sin(a) * outer * 0.72);
                        ctx.lineTo(cx + Math.cos(a) * outer, cy + Math.sin(a) * outer);
                        ctx.stroke();
                    }
                } else if (root.glyph === "priority") {
                    const cx = w * 0.5;
                    ctx.beginPath();
                    ctx.lineWidth = Math.max(1.35, Math.min(w, h) * 0.11);
                    ctx.moveTo(cx, h * 0.16);
                    ctx.lineTo(cx, h * 0.58);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.arc(cx, h * 0.80, Math.max(1.1, Math.min(w, h) * 0.075), 0, Math.PI * 2);
                    ctx.fill();
                } else if (root.glyph === "send") {
                    ctx.beginPath();
                    ctx.moveTo(w * 0.18, h * 0.20);
                    ctx.lineTo(w * 0.84, h * 0.50);
                    ctx.lineTo(w * 0.18, h * 0.80);
                    ctx.lineTo(w * 0.32, h * 0.50);
                    ctx.closePath();
                    ctx.stroke();
                }
            }
        }
    }
}
