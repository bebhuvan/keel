import QtQuick

// The last two minutes as a crisp inked trace, newest at the right edge, with
// a subtle vertical fade beneath and a dot on the latest value. Values are
// 0..1; a short history starts partway across rather than stretching. Optional
// `secondaryValues` draws a second series (e.g. upload beside download).
// Repaints are skipped while hidden so off-screen pages cost zero CPU.
Item {
    id: trace

    property var values: []
    property var secondaryValues: []
    property int slots: 60
    property color ink: theme.foreground
    property color secondaryInk: theme.muted
    property bool grid: true
    property bool showScale: false

    function repaint() {
        if (visible)
            canvas.requestPaint()
    }

    onVisibleChanged: if (visible) canvas.requestPaint()
    onValuesChanged: repaint()
    onSecondaryValuesChanged: repaint()
    onInkChanged: repaint()
    onSecondaryInkChanged: repaint()
    onGridChanged: repaint()

    Connections {
        target: theme
        function onChanged() {
            trace.repaint()
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        onWidthChanged: trace.repaint()
        onHeightChanged: trace.repaint()
        onPaint: {
            const g = getContext("2d")
            g.reset()
            const w = width, h = height
            if (w <= 0 || h <= 0)
                return

            const axisPad = trace.showScale && trace.grid ? 36 : 0
            const plotW = Math.max(10, w - axisPad)

            g.fillStyle = theme.line
            for (const f of trace.grid ? [0, 0.5, 1] : [0])
                g.fillRect(0, Math.round((h - 1) * (1 - f)), plotW, 1)

            const right = plotW - 4
            const step = right / (trace.slots - 1)

            function drawSeries(series, color, fillAlpha, lineW, withDot) {
                const n = Math.min(series.length, trace.slots)
                if (n < 2)
                    return
                const x = i => right - (n - 1 - i) * step
                const y = i => 4 + (h - 8) * (1 - Math.max(0, Math.min(1, series[series.length - n + i])))

                g.beginPath()
                g.moveTo(x(0), y(0))
                for (let i = 1; i < n; i++)
                    g.lineTo(x(i), y(i))
                g.lineWidth = lineW
                g.lineJoin = "round"
                g.lineCap = "round"
                g.strokeStyle = color
                g.stroke()

                if (fillAlpha > 0) {
                    const grad = g.createLinearGradient(0, 0, 0, h)
                    grad.addColorStop(0, Qt.rgba(color.r, color.g, color.b, fillAlpha))
                    grad.addColorStop(1, Qt.rgba(color.r, color.g, color.b, 0.0))
                    g.lineTo(x(n - 1), h - 1)
                    g.lineTo(x(0), h - 1)
                    g.closePath()
                    g.fillStyle = grad
                    g.fill()
                }

                if (withDot) {
                    g.beginPath()
                    g.arc(x(n - 1), y(n - 1), 2.8, 0, 2 * Math.PI)
                    g.fillStyle = color
                    g.fill()
                }
            }

            if (trace.secondaryValues && trace.secondaryValues.length >= 2)
                drawSeries(trace.secondaryValues, trace.secondaryInk, 0.0, 1.25, false)

            drawSeries(trace.values, trace.ink, theme.dark ? 0.14 : 0.08, 1.75, true)
        }
    }

    PlainText {
        visible: trace.showScale && trace.grid
        anchors { right: parent.right; top: parent.top; topMargin: -2 }
        text: "100%"
        color: theme.muted
        font.pixelSize: 10
    }
    PlainText {
        visible: trace.showScale && trace.grid
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: "50%"
        color: theme.muted
        font.pixelSize: 10
    }
    PlainText {
        visible: trace.showScale && trace.grid
        anchors { right: parent.right; bottom: parent.bottom; bottomMargin: -2 }
        text: "0%"
        color: theme.muted
        font.pixelSize: 10
    }
}
