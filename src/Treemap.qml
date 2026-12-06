import QtQuick

// A monochrome Swiss-print squarified treemap of the current folder's entries.
// No rainbow colours: subtle ink steps on Keel's flat surface, crisp 1 px
// hairlines, labels only where they fit cleanly, and direct click/double-click
// sync with the folder list below.
Item {
    id: map

    property var entries: []
    property int selectedIndex: -1
    property int hoveredIndex: -1
    property var tiles: []

    signal picked(int index)
    signal entered(int index)

    function relayout() {
        const w = width
        const h = height
        if (w <= 4 || h <= 4 || !entries || entries.length === 0) {
            tiles = []
            return
        }
        // Build normalized items with positive area.
        let total = 0
        const items = []
        for (let i = 0; i < entries.length; i++) {
            const f = Math.max(0.0001, Number(entries[i].fraction) || 0)
            total += f
            items.push({ index: i, weight: f, entry: entries[i] })
        }
        if (total <= 0) {
            tiles = []
            return
        }
        const totalArea = w * h
        for (let i = 0; i < items.length; i++)
            items[i].area = (items[i].weight / total) * totalArea

        // Standard Bruls-Huizing-van Wijk squarified treemap layout.
        const out = []
        let rx = 0, ry = 0, rw = w, rh = h
        let pos = 0

        function worst(row, side) {
            if (row.length === 0 || side <= 0)
                return Infinity
            let sum = 0, maxA = 0, minA = Infinity
            for (let i = 0; i < row.length; i++) {
                const a = row[i].area
                sum += a
                if (a > maxA) maxA = a
                if (a < minA) minA = a
            }
            const s2 = side * side
            const sum2 = sum * sum
            return Math.max((s2 * maxA) / sum2, sum2 / (s2 * minA))
        }

        function layoutRow(row) {
            let sum = 0
            for (let i = 0; i < row.length; i++)
                sum += row[i].area
            const horizontal = rw >= rh
            const thickness = horizontal ? (rh > 0 ? sum / rh : 0) : (rw > 0 ? sum / rw : 0)
            let offset = 0
            for (let i = 0; i < row.length; i++) {
                const len = thickness > 0 ? row[i].area / thickness : 0
                const tx = horizontal ? rx : rx + offset
                const ty = horizontal ? ry + offset : ry
                const tw = horizontal ? thickness : len
                const th = horizontal ? len : thickness
                out.push({
                    index: row[i].index,
                    entry: row[i].entry,
                    x: tx,
                    y: ty,
                    w: tw,
                    h: th
                })
                offset += len
            }
            if (horizontal) {
                rx += thickness
                rw = Math.max(0, rw - thickness)
            } else {
                ry += thickness
                rh = Math.max(0, rh - thickness)
            }
        }

        while (pos < items.length && rw > 1 && rh > 1) {
            const side = Math.min(rw, rh)
            const row = [items[pos++]]
            let best = worst(row, side)
            while (pos < items.length) {
                const next = row.concat([items[pos]])
                const wNext = worst(next, side)
                if (wNext <= best) {
                    row.push(items[pos++])
                    best = wNext
                } else {
                    break
                }
            }
            layoutRow(row)
        }
        tiles = out
    }

    onEntriesChanged: relayout()
    onWidthChanged: relayout()
    onHeightChanged: relayout()

    Rectangle {
        anchors.fill: parent
        color: theme.line
    }

    Repeater {
        model: map.tiles
        Item {
            id: tile
            required property var modelData
            readonly property int entryIndex: modelData.index
            readonly property var entry: modelData.entry
            readonly property bool selected: entryIndex === map.selectedIndex
            readonly property bool hovered: entryIndex === map.hoveredIndex
            readonly property bool isOther: entry.other === true

            x: Math.round(modelData.x) + 1
            y: Math.round(modelData.y) + 1
            width: Math.max(0, Math.round(modelData.x + modelData.w) - Math.round(modelData.x) - 1)
            height: Math.max(0, Math.round(modelData.y + modelData.h) - Math.round(modelData.y) - 1)

            // Monochrome Braun-like ink steps: largest tiles slightly richer,
            // smaller tiles quieter; hover/select lifts cleanly.
            readonly property real stepAlpha: isOther ? 0.02
                : Math.max(0.03, (theme.dark ? 0.14 : 0.09) - entryIndex * 0.008)

            Rectangle {
                anchors.fill: parent
                color: theme.background
            }
            Rectangle {
                anchors.fill: parent
                color: tile.selected || tile.hovered
                    ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.dark ? 0.20 : 0.13)
                    : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, tile.stepAlpha)
                border.width: tile.selected ? 1.5 : 0
                border.color: theme.accent
            }

            Column {
                visible: tile.width >= 58 && tile.height >= 28
                anchors {
                    left: parent.left; leftMargin: 8
                    right: parent.right; rightMargin: 8
                    top: parent.top; topMargin: 6
                }
                spacing: 2
                PlainText {
                    width: parent.width
                    text: tile.entry.name + (tile.entry.directory ? "/" : "")
                    color: tile.isOther ? theme.secondary : theme.foreground
                    font.pixelSize: tile.width >= 120 && tile.height >= 54 ? 12 : 11
                    font.weight: tile.selected ? Font.Medium : Font.Normal
                    elide: Text.ElideRight
                }
                PlainText {
                    visible: tile.height >= 44
                    width: parent.width
                    text: tile.entry.size
                    color: theme.secondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: tile.entry.directory ? Qt.PointingHandCursor : Qt.ArrowCursor
                onEntered: map.hoveredIndex = tile.entryIndex
                onExited: if (map.hoveredIndex === tile.entryIndex) map.hoveredIndex = -1
                onClicked: map.picked(tile.entryIndex)
                onDoubleClicked: map.entered(tile.entryIndex)
            }
        }
    }
}
