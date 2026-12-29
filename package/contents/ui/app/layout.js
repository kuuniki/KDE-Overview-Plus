.pragma library
// Places window previews the way GNOME Shell does (js/ui/workspace.js, GPL-2.0-or-later).
// SPDX-License-Identifier: GPL-2.0-or-later

const MAX_SCALE = 0.95;

function lerp(a, b, t) {
    return a + (b - a) * t;
}

function clamp(value, low, high) {
    return Math.min(Math.max(value, low), high);
}

// Small windows get up to 1.5x extra room so they stay readable.
function windowScale(win, screenHeight) {
    return lerp(1.5, 1, win.height / screenHeight);
}

function buildRows(windows, rowCount, screenHeight) {
    let total = 0;
    for (const w of windows) {
        total += w.width * windowScale(w, screenHeight);
    }
    const ideal = total / rowCount;
    const sorted = windows.slice().sort((a, b) => (a.y + a.height / 2) - (b.y + b.height / 2));

    const rows = [];
    let next = 0;
    for (let i = 0; i < rowCount; i++) {
        const row = {windows: [], fullWidth: 0, fullHeight: 0};
        rows.push(row);
        for (; next < sorted.length; next++) {
            const w = sorted[next];
            const s = windowScale(w, screenHeight);
            const width = w.width * s;
            row.fullHeight = Math.max(row.fullHeight, w.height * s);
            const fits = row.fullWidth + width <= ideal
                || Math.abs(1 - (row.fullWidth + width) / ideal) < Math.abs(1 - row.fullWidth / ideal);
            if (!fits && i !== rowCount - 1) {
                break;
            }
            row.windows.push(w);
            row.fullWidth += width;
        }
        row.windows.sort((a, b) => (a.x + a.width / 2) - (b.x + b.width / 2));
    }

    let widest = rows[0];
    let gridHeight = 0;
    for (const row of rows) {
        if (row.fullWidth > widest.fullWidth) {
            widest = row;
        }
        gridHeight += row.fullHeight;
    }
    return {rows, columns: widest.windows.length, gridWidth: widest.fullWidth, gridHeight};
}

function measure(layout, area, spacing) {
    const hspace = (layout.columns - 1) * spacing;
    const vspace = (layout.rows.length - 1) * spacing;
    layout.scale = Math.min((area.width - hspace) / layout.gridWidth,
                            (area.height - vspace) / layout.gridHeight, MAX_SCALE);
    layout.space = (layout.gridWidth * layout.scale + hspace) * (layout.gridHeight * layout.scale + vspace)
        / (area.width * area.height);
}

function isBetter(old, now) {
    const space = (now.space - old.space) * 0.1;
    const scale = now.scale - old.scale;
    if (now.scale > old.scale) {
        return now.space > old.space || scale > space;
    }
    return now.space > old.space && space > scale;
}

// windows: [{key, x, y, width, height}] on the screen.
// workArea: size used to choose the rows. area: size of the workspace card to place them in.
// Returns {key: {x, y, width, height}} relative to the card.
function place(windows, workArea, area, screenHeight, spacing) {
    const slots = {};
    if (windows.length === 0) {
        return slots;
    }

    let best = null;
    let lastColumns = -1;
    for (let rowCount = 1; ; rowCount++) {
        const columns = Math.ceil(windows.length / rowCount);
        if (columns === lastColumns) {
            break;
        }
        const layout = buildRows(windows, rowCount, screenHeight);
        measure(layout, workArea, spacing);
        if (best && !isBetter(best, layout)) {
            break;
        }
        best = layout;
        lastColumns = columns;
    }

    const rows = best.rows;
    const scale = best.scale;
    const vspace = (rows.length - 1) * spacing;
    let content = 0;
    for (const row of rows) {
        row.height = row.fullHeight * scale;
        content += row.height;
    }
    const extraV = Math.min(1, (area.height - vspace) / content);

    let compensation = 0;
    let y = 0;
    for (const row of rows) {
        const hspace = (row.windows.length - 1) * spacing;
        const width = row.fullWidth * scale;
        const extraH = Math.min(1, (area.width - hspace) / width);
        row.extra = Math.min(extraH, extraV);
        if (extraH < extraV) {
            compensation += (extraV - extraH) * row.height;
        }
        row.x = Math.max(area.width - (width * row.extra + hspace), 0) / 2;
        row.y = Math.max(area.height - (content + vspace), 0) / 2 + y;
        y += row.height * row.extra + spacing;
    }

    for (const row of rows) {
        let x = row.x;
        const rowY = row.y + compensation / 2;
        const rowHeight = row.height * row.extra;
        for (const w of row.windows) {
            const cell = scale * windowScale(w, screenHeight) * row.extra;
            const s = Math.min(cell, MAX_SCALE);
            const width = w.width * s;
            const height = w.height * s;
            slots[w.key] = {
                x: Math.floor(x + (w.width * cell - width) / 2),
                y: Math.floor(rows.length === 1 ? rowY + (rowHeight - height) / 2
                                                : rowY + rowHeight - w.height * cell),
                width: width,
                height: height,
            };
            x += w.width * cell + spacing;
        }
    }
    return slots;
}
