import QtQuick

// A calm, Swiss-print two-level squarified treemap of the current folder.
// Large folders reveal their biggest subfolders inside, tail crumbs collapse
// cleanly into one "Other" tile, and hovering any tile (or nested subfolder)
// shows its exact name, size and share in the quiet bar below.
Item {
    id: map

    property var entries: []
    property int selectedIndex: -1
    property int hoveredIndex: -1
    property string hoveredLabel: ""
    property string hoveredDetail: ""
    property var tiles: []

    signal picked(int index)
    signal entered(int index)

    // Squarified treemap layout (Bruls-Huizing-van Wijk).
    function squarify(rawItems, x0, y0, w, h, maxTiles, minShare) {
        if (w <= 4 || h <= 4 || !rawItems || rawItems.length === 0)
            return []
        let total = 0
        const kept = []
        let otherWeight = 0
        let otherCount = 0

        for (let i = 0; i < rawItems.length; i++) {
            const f = Math.max(0, Number(rawItems[i].fraction) || 0)
            if (f <= 0)
                continue
            total += f
        }
        if (total <= 0)
            return []

        for (let i = 0; i < rawItems.length; i++) {
            const e = rawItems[i]
            const f = Math.max(0, Number(e.fraction) || 0)
            if (f <= 0)
                continue
            const share = f / total
            if (e.other === true || kept.length >= maxTiles || (kept.length >= 3 && share < minShare)) {
                otherWeight += f
                otherCount += 1
            } else {
                kept.push({ index: i, weight: f, share: share, entry: e, isOther: false })
            }
        }
        if (otherWeight > 0) {
            kept.push({
                index: -1,
                weight: otherWeight,
                share: otherWeight / total,
                entry: {
                    name: otherCount > 1 ? otherCount + " smaller" : "smaller",
                    size: Math.round((otherWeight / total) * 100) + "%",
                    directory: false,
                    other: true,
                    children: []
                },
                isOther: true
            })
        }

        const totalArea = w * h
        for (let i = 0; i < kept.length; i++)
            kept[i].area = (kept[i].weight / total) * totalArea

        const out = []
        let rx = x0, ry = y0, rw = w, rh = h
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
                    share: row[i].share,
                    isOther: row[i].isOther,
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

        while (pos < kept.length && rw > 1 && rh > 1) {
            const side = Math.min(rw, rh)
            const row = [kept[pos++]]
            let best = worst(row, side)
            while (pos < kept.length) {
                const next = row.concat([kept[pos]])
                const wNext = worst(next, side)
                if (wNext <= best) {
                    row.push(kept[pos++])
                    best = wNext
                } else {
                    break
                }
            }
            layoutRow(row)
        }
        return out
    }

    function relayout() {
        const w = canvasArea.width
        const h = canvasArea.height
        const top = squarify(entries, 0, 0, w, h, 8, 0.018)
        for (let i = 0; i < top.length; i++) {
            const t = top[i]
            const children = t.entry && t.entry.children ? t.entry.children : []
            if (!t.isOther && children.length > 0 && t.w >= 150 && t.h >= 100) {
                const innerW = Math.max(0, t.w - 16)
                const innerH = Math.max(0, t.h - 42)
                t.subtiles = squarify(children, 0, 0, innerW, innerH, 7, 0.035)
            } else {
                t.subtiles = []
            }
        }
        tiles = top
    }

    onEntriesChanged: {
        hoveredIndex = -1
        hoveredLabel = ""
        hoveredDetail = ""
        relayout()
    }

    readonly property var activeEntry: {
        if (hoveredLabel !== "")
            return { label: hoveredLabel, detail: hoveredDetail }
        if (selectedIndex >= 0 && selectedIndex < entries.length) {
            const e = entries[selectedIndex]
            return {
                label: e.name + (e.directory ? "/" : ""),
                detail: e.size + "  ·  " + Math.max(1, Math.round((e.fraction || 0) * 100)) + "%"
            }
        }
        return { label: "", detail: "" }
    }

    Item {
        id: canvasArea
        width: parent.width
        height: parent.height - 26
        onWidthChanged: map.relayout()
        onHeightChanged: map.relayout()

        Repeater {
            model: map.tiles
            Item {
                id: tile
                required property var modelData
                readonly property int entryIndex: modelData.index
                readonly property var entry: modelData.entry
                readonly property bool isOther: modelData.isOther === true
                readonly property bool selected: !isOther && entryIndex === map.selectedIndex
                readonly property bool hovered: !isOther && entryIndex === map.hoveredIndex
                readonly property bool hasSubtiles: modelData.subtiles && modelData.subtiles.length > 0
                readonly property int gap: 4

                x: Math.round(modelData.x) + (modelData.x > 0 ? gap / 2 : 0)
                y: Math.round(modelData.y) + (modelData.y > 0 ? gap / 2 : 0)
                width: Math.max(0, Math.round(modelData.x + modelData.w) - Math.round(modelData.x)
                                   - (modelData.x > 0 ? gap / 2 : 0)
                                   - (modelData.x + modelData.w < canvasArea.width - 1 ? gap / 2 : 0))
                height: Math.max(0, Math.round(modelData.y + modelData.h) - Math.round(modelData.y)
                                    - (modelData.y > 0 ? gap / 2 : 0)
                                    - (modelData.y + modelData.h < canvasArea.height - 1 ? gap / 2 : 0))

                readonly property real baseAlpha: isOther ? (theme.dark ? 0.03 : 0.025)
                    : Math.max(0.04, (theme.dark ? 0.11 : 0.065) - Math.max(0, entryIndex) * 0.006)

                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(4, theme.radius)
                    color: tile.selected
                        ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, theme.dark ? 0.14 : 0.08)
                        : tile.hovered
                            ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.dark ? 0.14 : 0.09)
                            : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, tile.baseAlpha)
                    border.width: 1
                    border.color: tile.selected ? theme.accent : theme.line
                }

                // Header for tiles with nested children.
                Item {
                    visible: tile.hasSubtiles
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8; bottomMargin: 0 }
                    height: 22
                    PlainText {
                        anchors { left: parent.left; right: parentSize.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: tile.entry.name + "/"
                        color: theme.foreground
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    PlainText {
                        id: parentSize
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: tile.entry.size + "  ·  " + Math.max(1, Math.round(tile.modelData.share * 100)) + "%"
                        color: theme.secondary
                        font.pixelSize: 11
                    }
                }

                // Nested second-level tiles inside big folders.
                Item {
                    visible: tile.hasSubtiles
                    x: 8
                    y: 34
                    width: Math.max(0, parent.width - 16)
                    height: Math.max(0, parent.height - 42)
                    Repeater {
                        model: tile.modelData.subtiles
                        Item {
                            id: sub
                            required property var modelData
                            readonly property var subEntry: modelData.entry
                            readonly property bool subOther: modelData.isOther === true
                            readonly property int sgap: 3
                            x: Math.round(modelData.x) + (modelData.x > 0 ? sgap / 2 : 0)
                            y: Math.round(modelData.y) + (modelData.y > 0 ? sgap / 2 : 0)
                            width: Math.max(0, Math.round(modelData.x + modelData.w) - Math.round(modelData.x)
                                               - (modelData.x > 0 ? sgap / 2 : 0)
                                               - (modelData.x + modelData.w < parent.width - 1 ? sgap / 2 : 0))
                            height: Math.max(0, Math.round(modelData.y + modelData.h) - Math.round(modelData.y)
                                                - (modelData.y > 0 ? sgap / 2 : 0)
                                                - (modelData.y + modelData.h < parent.height - 1 ? sgap / 2 : 0))

                            Rectangle {
                                anchors.fill: parent
                                radius: Math.min(3, theme.radius)
                                color: subArea.containsMouse
                                    ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, theme.dark ? 0.18 : 0.12)
                                    : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b,
                                              sub.subOther ? (theme.dark ? 0.03 : 0.025)
                                                           : Math.max(0.04, (theme.dark ? 0.12 : 0.075) - Math.max(0, sub.modelData.index) * 0.009))
                                border.width: 1
                                border.color: subArea.containsMouse ? theme.secondary : theme.line
                            }

                            Column {
                                visible: sub.width >= 56 && sub.height >= 26
                                anchors { left: parent.left; leftMargin: 7; right: parent.right; rightMargin: 7; top: parent.top; topMargin: 5 }
                                spacing: 1
                                PlainText {
                                    width: parent.width
                                    text: sub.subEntry.name + (sub.subEntry.directory ? "/" : "")
                                    color: sub.subOther ? theme.secondary : theme.foreground
                                    font.pixelSize: sub.width >= 110 && sub.height >= 48 ? 12 : 11
                                    elide: Text.ElideRight
                                }
                                PlainText {
                                    visible: sub.height >= 40
                                    width: parent.width
                                    text: sub.subEntry.size
                                    color: theme.secondary
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: subArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    map.hoveredIndex = tile.entryIndex
                                    map.hoveredLabel = tile.entry.name + "/" + sub.subEntry.name + (sub.subEntry.directory ? "/" : "")
                                    map.hoveredDetail = sub.subEntry.size
                                }
                                onExited: {
                                    if (map.hoveredIndex === tile.entryIndex) {
                                        map.hoveredIndex = -1
                                        map.hoveredLabel = ""
                                        map.hoveredDetail = ""
                                    }
                                }
                                onClicked: if (!tile.isOther) map.picked(tile.entryIndex)
                                onDoubleClicked: if (!tile.isOther) map.entered(tile.entryIndex)
                            }
                        }
                    }
                }

                // Standalone label for tiles without nested children.
                Column {
                    visible: !tile.hasSubtiles && tile.width >= 54 && tile.height >= 28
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
                        font.pixelSize: tile.width >= 110 && tile.height >= 50 ? 12 : 11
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
                    visible: !tile.hasSubtiles
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: !tile.isOther && tile.entry.directory ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onEntered: {
                        map.hoveredIndex = tile.entryIndex
                        map.hoveredLabel = tile.entry.name + (tile.entry.directory ? "/" : "")
                        map.hoveredDetail = tile.entry.size + "  ·  " + Math.max(1, Math.round(tile.modelData.share * 100)) + "%"
                    }
                    onExited: {
                        if (map.hoveredIndex === tile.entryIndex) {
                            map.hoveredIndex = -1
                            map.hoveredLabel = ""
                            map.hoveredDetail = ""
                        }
                    }
                    onClicked: if (!tile.isOther) map.picked(tile.entryIndex)
                    onDoubleClicked: if (!tile.isOther) map.entered(tile.entryIndex)
                }
            }
        }
    }

    // Quiet inspection strip below the treemap: shows hovered or selected tile.
    Item {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 20
        PlainText {
            anchors { left: parent.left; right: mapDetail.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: map.activeEntry.label
            color: theme.secondary
            font.pixelSize: 11
            elide: Text.ElideMiddle
        }
        PlainText {
            id: mapDetail
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: map.activeEntry.detail
            color: theme.muted
            font.pixelSize: 11
        }
    }
}
