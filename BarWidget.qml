import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Ui

// Slider for the transparency of the active window: a Foot terminal's background, or another app's whole window. transparency.sh beside this file does the work;
// the saved value is the alpha in ~/.config/foot/foot.ini.
BarWidget {
  id: root
  moduleName: "rootartisan.window-transparency"
  implicitWidth: row.implicitWidth
  implicitHeight: label.implicitHeight

  readonly property string home: Quickshell.env("HOME")
  readonly property string tool: decodeURIComponent(String(Qt.resolvedUrl("transparency.sh")).replace("file://", ""))
  property int percent: 0
  property string target: "" // address of the active window; empty = the terminals
  property string targetName: ""
  property int targetPercent: 0
  property int targetLimit: 50 // past this an app's own text cannot be read, unless hypr-clear-text keeps it solid
  readonly property int limit: target ? targetLimit : 100
  readonly property int current: target ? targetPercent : percent
  property int shown: slider.dragging ? Math.round(slider.liveValue) : current
  property var waiting: [] // requests while the script still runs, each with its own window address

  Component.onCompleted: Quickshell.execDetached(["bash", root.tool, "--open"]) // the windows that were already there

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function preview(value) { root.send(root.target ? "--window" : "--preview", value) }
  function keep(value) {
    if (root.target) root.targetPercent = Math.round(value)
    else root.percent = Math.round(value)
    root.send(root.target ? "--keep" : "--save", value)
  }

  // Which window is active. Not while dragging: the slider stays with the window it started on.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "activewindowv2") look.restart()
      else if (event.name === "openwindow") {
        opened.restart()
        const address = "0x" + String(event.data).split(",")[0]
        if (/^0x[0-9a-f]+$/.test(address)) Quickshell.execDetached(["bash", root.tool, "--open", address])
      }
    }
  }
  // A new terminal starts with the theme's text colors: give it the ones for this transparency.
  Timer { id: opened; interval: 400; onTriggered: if (slider.dragging) restart(); else root.send("--preview", root.percent) }
  Timer { id: look; interval: 80; running: true; onTriggered: if (slider.dragging) restart(); else reader.running = true }
  Process {
    id: reader
    command: ["bash", root.tool, "--read"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (slider.dragging) { look.restart(); return } // the drag keeps its window; read again after it
        const found = text.trim().match(/^(0x[0-9a-f]+) (\d+) (\d+) ?(.*)$/)
        root.targetPercent = found ? Number(found[2]) : 0
        root.targetLimit = found ? Number(found[3]) : 50
        root.targetName = found ? found[4].replace(/[<>&]/g, "").slice(0, 40) : ""
        root.target = found ? found[1] : ""
      }
    }
  }

  // A request carries the window it was made for. A newer one replaces a waiting one only if it is the same kind for the same window, so a kept value is never dropped.
  function send(option, value) {
    const address = option === "--window" || option === "--keep" ? root.target : ""
    root.waiting = root.waiting.filter(old => old.option !== option || old.address !== address).concat([{ option: option, value: Math.round(value), address: address }])
    if (!script.running) root.next()
  }
  function next() {
    if (!root.waiting.length) return
    const request = root.waiting[0]
    root.waiting = root.waiting.slice(1)
    script.command = ["bash", root.tool, request.option, String(request.value)].concat(request.address ? [request.address] : [])
    script.running = true
  }

  Process {
    id: script
    onExited: root.next()
  }

  FileView {
    path: root.home + "/.config/foot/foot.ini"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      const all = text().match(/^\s*alpha\s*=\s*[0-9.]+/gm)
      if (all) root.percent = Math.round(100 * (1 - Number(all[all.length - 1].split("=")[1])))
    }
  }

  // A theme change repaints the open terminals with the theme's own alpha: put ours back after it.
  FileView {
    path: root.home + "/.local/state/omarchy/current/theme.name"
    watchChanges: true
    printErrors: false
    onFileChanged: { reload(); themeChanged.restart() }
  }
  Timer { id: themeChanged; interval: 1500; onTriggered: root.send("--theme", 0) }

  Row {
    id: row
    anchors.verticalCenter: parent.verticalCenter

    WidgetButton {
      id: label
      bar: root.bar
      text: (root.target ? "\u{F05AF} " : "\u{F018D} ") + root.shown + "%"
      tooltipText: root.target ? strings.t("window").arg(root.targetName).arg(root.shown) : strings.t("tooltip").arg(root.shown)
      interactive: false
    }
    PanelSlider {
      id: slider
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(110)
      height: label.height
      bar: root.bar
      minimum: 0
      maximum: root.limit
      step: 5
      integer: true
      knobSize: 12
      value: root.current
      onMoved: function(value) { root.preview(value) }
      onReleased: function(value) { root.keep(value) }
    }
  }

  // The bar lays its own MouseArea over every widget (it reorders them by dragging), so the slider
  // never sees a press. This area goes into the same slot, above the bar's one, over the slider only;
  // the icon beside it still moves the widget.
  readonly property Item slot: {
    let item = root.parent
    while (item && typeof item.traySectionContains !== "function") item = item.parent
    return item
  }

  MouseArea {
    id: grip
    parent: root.slot || root
    z: 10
    x: row.x + slider.x
    y: 0
    width: slider.width
    height: parent.height
    acceptedButtons: Qt.LeftButton
    preventStealing: true
    cursorShape: Qt.PointingHandCursor

    function follow(x) {
      const inset = slider.knobSize / 2
      const next = Math.round(root.limit * Math.max(0, Math.min(1, (x - inset) / (width - 2 * inset))))
      if (next === slider.liveValue) return
      slider.liveValue = next
      slider.moved(next)
    }

    onPressed: function(mouse) { slider.dragging = true; follow(mouse.x) }
    onPositionChanged: function(mouse) { if (slider.dragging) follow(mouse.x) }
    onReleased: { slider.released(slider.liveValue); slider.dragging = false }
    onCanceled: { slider.dragging = false; slider.liveValue = root.current; root.preview(root.current) }
  }
}
