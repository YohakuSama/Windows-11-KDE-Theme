// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Move through visible, enabled menu rows, wrapping in either direction.
function nextEnabledIndex(available, current, direction) {
    const count = available.length;
    if (count === 0) return -1;
    const step = direction < 0 ? -1 : 1;
    const start = current >= 0 && current < count ? current : (step > 0 ? -1 : 0);
    for (let offset = 1; offset <= count; ++offset) {
        const index = (start + step * offset + count * 2) % count;
        if (available[index]) return index;
    }
    return -1;
}

// Account and power use the same placement in logical scene coordinates.
// Prefer above the footer, then below if there is more space there, and
// keep the final rectangle inside the Start surface.
function popupPosition(anchor, width, height, popupWidth, popupHeight, gap, edge, alignLeft) {
    const alignedX = alignLeft ? anchor.x : anchor.x + anchor.width - popupWidth;
    const above = anchor.y - popupHeight - gap;
    const below = anchor.y + anchor.height + gap;
    const y = above >= edge || below + popupHeight > height - edge ? above : below;
    return {
        x: Math.max(edge, Math.min(alignedX, width - popupWidth - edge)),
        y: Math.max(edge, Math.min(y, height - popupHeight - edge))
    };
}
