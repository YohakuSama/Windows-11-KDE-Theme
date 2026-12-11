// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

.import "controlMetrics.js" as ControlMetrics

// Microsoft Windows 11 app-icon construction specifies 16px tray and
// 24px taskbar app icon resources at 100%, 24px/36px at 150%.
// The 16px value is the optical design slot, not a requirement to render
// every SVG at 16px. Imported glyphs already fill ~23/24 of their canvas;
// older fallback artwork can contain substantial transparent padding.
// Normalize only the latter, and let Qt apply display DPI exactly once.
const defaultTraySize = 16;
function iconSize(thickness, scaleToFit) {
    const limit = Math.max(1, Math.floor(thickness));
    const requested = scaleToFit ? Math.max(defaultTraySize, Math.min(32, Math.round(limit / 3))) : defaultTraySize;
    return Math.min(limit, requested);
}

function coreIconSize(thickness, scaleToFit) {
    return iconSize(thickness, scaleToFit);
}

// KDE Kirigami SVG rasterization optical calibration (shared via ControlMetrics):
// - Chevron ("^", U+E70E): 16 DIP (18x10px at 150%, +1 DIP horizontal panel baseline offset).
// - Status pictograms (Wi-Fi, Volume, Battery): 18 DIP (27x20px, 27x22px, 33x22px at 150%),
//   with full-bleed 1.000em glyphs (Bluetooth, USB, Clipboard, etc.) optically normalized
//   to ~21-22px tall so every tray indicator shares one harmonious height band.
// - Third-party freedesktop SNI / BackgroundApp icons & Notification Bell: 17 DIP (~22px ink).
// - Full-em CJK IME indicators ("中"/"英"): 16 DIP (21-22px ink at 150%, 15 DIP text fallback).
function panelChevronExtent(slotSize, maxExtent) {
    return ControlMetrics.panelChevronExtent(slotSize, maxExtent);
}

function panelStatusGlyphExtent(slotSize, maxExtent) {
    return ControlMetrics.panelStatusGlyphExtent(slotSize, maxExtent);
}

function panelAppIconExtent(slotSize, maxExtent) {
    return ControlMetrics.panelAppIconExtent(slotSize, maxExtent);
}

function overflowStatusGlyphExtent(slotSize, maxExtent) {
    return ControlMetrics.overflowStatusGlyphExtent(slotSize, maxExtent);
}

function overflowAppIconExtent(slotSize, maxExtent) {
    return ControlMetrics.overflowAppIconExtent(slotSize, maxExtent);
}

function panelImeGlyphExtent(slotSize, maxExtent) {
    return ControlMetrics.panelImeGlyphExtent(slotSize, maxExtent);
}

function panelBellGlyphExtent(slotSize, maxExtent) {
    return ControlMetrics.panelProminentGlyphExtent(slotSize, maxExtent);
}

function panelImeFontPixelSize(slotSize, maxExtent) {
    return ControlMetrics.panelImeFontPixelSize(slotSize, maxExtent);
}

// Match the visible size of the normalized imports (~23/24) without
// enlarging already-full artwork. The cap preserves intentional shapes and
// prevents tiny/broken glyphs from producing oversized canvases.
function opticalPlacement(bounds, slotWidth, slotHeight) {
    const extent = Math.max(bounds.width, bounds.height);
    const valid = Number.isFinite(extent) && extent > 0
        && Number.isFinite(bounds.x) && Number.isFinite(bounds.y);
    const b = valid ? bounds : {x: 0, y: 0, width: 1, height: 1};
    const factor = valid && extent < 0.90 ? Math.min(1.5, (23 / 24) / extent) : 1;
    const side = Math.max(0, Math.min(slotWidth, slotHeight)) * factor;
    return {
        width: side, height: side, factor: factor,
        x: (slotWidth - side) / 2 + (0.5 - b.x - b.width / 2) * side,
        y: (slotHeight - side) / 2 + (0.5 - b.y - b.height / 2) * side
    };
}

// Wi-Fi signal bars must not grow or move when the signal level changes.
// The importer already uses a common transform for each of these families.
function networkReferenceName(name) {
    const n = String(name || "");
    if (/^network-wireless-(?:connected-)?[0-9]+-symbolic$/.test(n))
        return "network-wireless-symbolic";
    if (/^network-wireless-(?:connected-)?[0-9]+-locked-symbolic$/.test(n))
        return "network-wireless-100-locked-symbolic";
    if (/^network-wireless-(?:connected-)?[0-9]+-limited-symbolic$/.test(n))
        return "network-wireless-100-limited-symbolic";
    if (/^network-mobile-[0-9]+(?:-[a-z0-9]+)?-symbolic$/.test(n))
        return "network-mobile-100-symbolic";
    return n;
}

// Native fallback host, distinct from the visible optical slot.
function coreRenderSize(displaySize) {
    if (displaySize < 16) return 16;
    if (displaySize <= 32) return 32;
    return 48;
}

// Windows 26300.9974 SystemTrayResources.xbf: SystemTrayIconContentPadding
// (4,0,4,0), referenced by ordinary image and battery content grids.
// Adapt the same padding along the primary axis on vertical panels.
const trayContentPadding = 4;
function paddedCoreContentLength(contentLength) {
    return Math.ceil(contentLength) + 2 * trayContentPadding;
}

function coreCellLength(size, coreSize, spacing) {
    return Math.max(cellLength(size, true, spacing), paddedCoreContentLength(coreSize) + 2);
}

function isQuickSettings(id) {
    return id === "org.kde.plasma.networkmanagement"
        || id === "org.kde.plasma.volume"
        || id === "org.kde.plasma.battery";
}

function cellLength(size, compact, spacing) {
    // Windows 11 26H2 SystemTrayResources.xbf rhythm:
    // - Standalone notification items & chevron ("^", USB, BT, IME): 26 DIP default cell
    //   (16 DIP icon + 5 DIP padding each side -> crisp ~14-16 DIP visual gaps).
    // - Quick Settings core status icons (Wi-Fi, Volume): 26 DIP cell (~9 DIP internal gap
    //   between 17 DIP glyphs, matching ControlCenterButton StackPanel spacing).
    const extra = spacing === 1 ? 6 : spacing === 6 ? 18 : 10;
    const opticalInset = Math.max(0, Math.min(4, size - 16));
    return Math.max(size + 4, size + extra - opticalInset - (compact ? 0 : 0));
}

// A contiguous system group has equal optical outer padding. Its first
// and last cells may contain different widths (Wi-Fi vs. battery + text).
// Keep the natural internal pitch; only add padding at the outside edges.
function systemEdgeInset(systemGroup, adjacentSystemGroup, cellLength, contentLength, outerPadding = 10) {
    if (!systemGroup || adjacentSystemGroup) return 0;
    const naturalInset = Math.max(0, (cellLength - contentLength) / 2);
    return Math.max(0, Math.round(outerPadding - naturalInset));
}

// A 48px taskbar has a centered 40px hover surface. The containment
// can be shorter due to its parent frame; never extend beyond that cell.
function groupHoverRect(run, panelExtent, vertical) {
    const cross = Math.max(0, Math.min(vertical ? run.width : run.height, panelExtent - 8));
    return vertical
        ? {x: run.x + (run.width - cross) / 2, y: run.y + 2,
           width: cross, height: Math.max(0, run.height - 4)}
        : {x: run.x + 2, y: run.y + (run.height - cross) / 2,
           width: Math.max(0, run.width - 4), height: cross};
}

function itemHoverRect(width, height, panelExtent, vertical) {
    const cross = Math.max(0, Math.min(vertical ? width : height, panelExtent - 8));
    return vertical
        ? {x: (width - cross) / 2, y: 0, width: cross, height: Math.max(0, height)}
        : {x: 0, y: (height - cross) / 2, width: Math.max(0, width), height: cross};
}

function visualIndex(index, count, vertical, reversed) {
    return vertical && reversed ? Math.max(0, count - index - 1) : index;
}

 // Group by physical adjacency, after the Qt layout has positioned the
 // delegates. Non-system icons always break a run (including in RTL).
function groupRects(cells, vertical) {
    const ordered = cells.filter(c => c.width > 0 && c.height > 0)
        .slice().sort((a, b) => vertical ? a.y - b.y : a.x - b.x);
    const result = [];
    let run = null;
    for (const c of ordered) {
        if (!c.systemGroup) {
            run = null;
            continue;
        }
        if (!run) {
            run = {x: c.x, y: c.y, width: c.width, height: c.height};
            result.push(run);
        } else {
            const right = Math.max(run.x + run.width, c.x + c.width);
            const bottom = Math.max(run.y + run.height, c.y + c.height);
            run.x = Math.min(run.x, c.x);
            run.y = Math.min(run.y, c.y);
            run.width = right - run.x;
            run.height = bottom - run.y;
        }
    }
    return result;
}

// Choose the run containing the clicked cell; keyboard activation uses the
// trailing system group in the actual (possibly mirrored) layout.
function anchorRun(runs, point, vertical, mirrored) {
    if (!runs || runs.length === 0) return null;
    if (point) {
        const hit = runs.find(r => point.x >= r.x && point.x <= r.x + r.width
            && point.y >= r.y && point.y <= r.y + r.height);
        if (hit) return hit;
    }
    return runs[!vertical && mirrored ? 0 : runs.length - 1];
}


// Windows 26300.9974 paginatedcontrolcenterview.xbf and controlcenterstyles.xbf.
// See docs/windows11-26h2-ui-parameters.json for literal and consumer evidence.
// Values are logical pixels; scale is the existing optional applet UI scale,
// not the screen devicePixelRatio.
const quickPanelWidth = 376;
const standardFlyoutWidth = 360;
const quickDetailMinimumHeight = 400;
const quickFooterHeight = 48;
const quickToggleHeight = 48;
const quickContentInset = 24;
const quickTileCaptionLines = 2;
const quickSliderRowHeight = 36;
const quickSliderGlyphSize = 20;
// Shared compact action height for Quick Settings detail pages.
const detailActionButtonHeight = 30;
// Shared detail-list row geometry across Wi-Fi, Bluetooth and device pages.
const detailRowOuterInset = 8;
const detailContentInset = 12;
const detailRowSpacing = 12;
const detailRowIconExtent = 24;
// Shared compact section/row geometry across Volume, Battery and ListRow.
const compactRowContentInset = 10;
const compactRowSpacing = 8;
const compactRowIconExtent = 20;
// Collapsible device-section chevron and expand transitions.
const sectionChevronExtent = 16;
const sectionChevronRotateDuration = 120;
const sectionExpandDuration = 150;
// SystemTrayResources.xbf: SystemTray_IconRotateDuration ("0:0:0.3", offset 21594).
const systemTrayChevronRotateDuration = 300;
const splitSecondaryExtent = 48;
// WinUI 21h1_themeresources.xbf / 21h1_generic.xbf: SliderTrackThemeHeight,
// SliderHorizontalHeight, SliderHorizontalThumbWidth/Height and inner thumb states.
const sliderTrackHeight = 4;
const sliderSlotHeight = 32;
const sliderThumbExtent = 18;
const sliderInnerThumbRest = 12;
const sliderInnerThumbHover = 14;
const sliderInnerThumbPressed = 10;
// Matches FluentScrollBar's 16px WinUI scroll input rail.
const scrollRailWidth = 16;
const mediaCardHeight = 178;
const mediaCardGap = 12;
const mediaButtonExtent = 40;
const mediaGlyphExtent = 16;
const mediaPlayPauseMargin = 26;

// Normal and split tiles use the same geometry and caption metrics.
function quickTileScale(buttonHeight) {
    return buttonHeight > 0 ? buttonHeight / quickToggleHeight : 1;
}

function quickTileCaptionHeight(scale, lineSpacing) {
    return Math.max(Math.round(30 * scale), Math.ceil(quickTileCaptionLines * lineSpacing));
}

function quickTileSpacing(scale) {
    return Math.round(8 * scale);
}

function quickTileRadius(scale) {
    return Math.max(3, Math.round(ControlMetrics.controlCornerRadius * scale));
}

function quickTileGlyphSize(scale) {
    return Math.max(12, Math.round(17 * scale));
}

function quickTileCaptionFontSize(scale) {
    return Math.max(10, Math.round(12 * scale));
}

function splitSecondaryWidth(width, scale) {
    // Clamp for a narrow cell; retain both targets with one shared border.
    return Math.max(0, Math.min(width / 2, Math.round(splitSecondaryExtent * scale)));
}

// The KDE card contains the paginated view without the outer Windows host
// frame. Overflow sizes dynamically to 1..5 columns x ceil(count / columns) rows.
const overflowMaxColumns = 5;
const overflowNominalCell = 40;
const overflowNominalInset = 8;

function flyoutWidth(availableWidth, scale, overflow, frameWidth, paginated = true, overflowCount = overflowMaxColumns) {
    const safeCols = Math.max(1, Math.min(overflowMaxColumns, Math.max(1, Math.floor(overflowCount || 1))));
    const base = overflow
        ? (safeCols * overflowNominalCell + 2 * overflowNominalInset)
        : (paginated ? quickPanelWidth : standardFlyoutWidth);
    return Math.max(1, Math.min(availableWidth, Math.round(base * scale)) - frameWidth);
}
// Overflow content and its native popup must use the same pitch. Size columns
// (1..5) and rows (ceil(count / columns)) dynamically to the live hidden-icon
// count like Windows 11 26H2 SystemTray OverflowFlyout UniformGrid, scrolling
// only when the grid exceeds the available screen work-area height.
function overflowGeometry(availableWidth, availableHeight, scale, count) {
    const safeCount = Math.max(1, Math.floor(count || 0));
    const columns = Math.max(1, Math.min(overflowMaxColumns, safeCount));
    const maxW = Math.max(1, Math.floor(availableWidth));
    const budget = Math.max(1, Math.floor(availableHeight));
    const nominalCell = Math.max(24, Math.round(overflowNominalCell * scale));
    const targetInset = Math.round(overflowNominalInset * scale);
    const rows = Math.max(1, Math.ceil(safeCount / columns));
    const prelimInnerBudget = Math.max(1, budget - 2 * targetInset);
    const maximumRows = Math.max(1, Math.floor(prelimInnerBudget / nominalCell));
    const scrolls = rows > maximumRows || rows * nominalCell > prelimInnerBudget;
    const desiredRail = scrolls ? scrollRailWidth : 0;
    const desiredWidth = columns * nominalCell + desiredRail + 2 * targetInset;
    const w = Math.max(1, Math.min(maxW, desiredWidth));
    const inset = Math.max(0, Math.min(targetInset,
        Math.floor((w - 1) / 2), Math.floor((budget - 1) / 2)));
    const innerWidth = Math.max(1, w - 2 * inset);
    const innerBudget = Math.max(1, budget - 2 * inset);
    const railWidth = scrolls ? Math.min(scrollRailWidth, Math.max(0, innerWidth - columns)) : 0;
    const cellWidth = (innerWidth - railWidth) / columns;
    const cellHeight = Math.max(1, Math.round(cellWidth));
    const visibleRows = Math.max(1, Math.min(rows, maximumRows));
    const contentHeight = Math.min(innerBudget, Math.max(1, visibleRows * cellHeight));
    return {
        columns,
        inset,
        rows,
        maximumRows,
        scrolls,
        railWidth,
        cellWidth,
        cellHeight,
        contentHeight,
        width: w,
        height: contentHeight + 2 * inset
    };
}

// Keep a real media session reachable whenever one complete tile row and
// the fixed controls fit beside its card. The grid can page later rows.
function mediaFits(availableHeight, minimumHomeHeight, mediaGap, mediaHeight) {
    return availableHeight >= minimumHomeHeight + mediaGap + mediaHeight;
}

function quickSettingsHeight(availableHeight, nominalHeight, detailMinimum = 0) {
    return Math.max(1, Math.min(availableHeight, Math.max(nominalHeight, detailMinimum)));
}
