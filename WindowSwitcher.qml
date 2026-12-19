import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

OverlayWindow {
  id: panel
  required property var dock
  property var addresses: []
  property int selected: 0
  readonly property int cell: Style.space(76)
  readonly property int pad: Style.space(18)
  readonly property color ink: Commons.Color.popups.text
  readonly property var entries: {
    var lookup = Object.create(null)
    for (var w of Hyprland.toplevels.values) lookup[String(w.address).replace(/^0x/, "")] = w
    return addresses.map(function(addr) {
      var w = lookup[addr.replace(/^0x/, "")]
      var app = w && w.wayland
      var entry = app ? dock.entryForAppId(app.appId) : null
      var name = entry ? entry.name : (app ? app.appId : "…")
      return {
        name: name,
        title: app && app.title ? app.title : name,
        icon: dock.iconFor({ key: entry ? entry.id : (app ? app.appId : ""), windows: [] }),
        minimized: !!(w && w.workspace && w.workspace.name === "special:minimized")
      }
    })
  }
  readonly property var current: entries[selected] || null
  shown: addresses.length > 0
  shownKeyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "kuraeow-window-switcher"
  mask: Region {}

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "configreloaded") panel.addresses = []
      if (event.name !== "custom") return
      var parts = String(event.data).split(":")
      if (parts[0] !== "kuraeow-switch") return
      if (parts[1] === "close") { panel.addresses = []; return }
      panel.addresses = parts[2].split(",")
      panel.selected = Number(parts[1]) - 1
    }
  }

  BorderSurface {
    id: card
    anchors.centerIn: parent
    width: Math.min(panel.width - panel.pad * 2, Math.max(Style.space(340), Math.min(9, panel.entries.length) * panel.cell + panel.pad * 2))
    height: content.implicitHeight + panel.pad * 2
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.space(2))
    radius: Style.cornerRadius
    Column {
      id: content
      width: parent.width - panel.pad * 2
      anchors.centerIn: parent
      spacing: Style.space(10)
      Item {
        width: parent.width
        height: label.implicitHeight
        Text {
          id: label
          width: parent.width - count.width - Style.space(12)
          text: panel.current ? panel.current.name : ""
          textFormat: Text.PlainText
          elide: Text.ElideRight
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          font.bold: true
          color: panel.ink
        }
        Text {
          id: count
          anchors.right: parent.right
          text: (panel.selected + 1) + " / " + panel.entries.length
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          color: panel.ink
          opacity: 0.65
        }
      }
      Item {
        width: parent.width
        height: panel.cell
        clip: true
        Row {
          x: width <= parent.width ? (parent.width - width) / 2 :
             Math.max(parent.width - width, Math.min(0, parent.width / 2 - (panel.selected + 0.5) * panel.cell))
          Repeater {
            model: panel.entries
            Item {
              required property var modelData
              required property int index
              width: panel.cell
              height: width
              Rectangle {
                anchors.fill: parent
                anchors.margins: Style.space(3)
                visible: index === panel.selected
                radius: Style.cornerRadius
                color: Style.selectedFillFor(panel.ink, Commons.Color.accent)
                border.width: Style.space(2)
                border.color: Commons.Color.accent
              }
              Image {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -Style.space(2)
                width: Style.space(42)
                height: width
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
                source: modelData.icon
                mipmap: true
              }
              Rectangle {
                visible: modelData.minimized
                width: Style.space(14)
                height: Style.space(2)
                color: panel.ink
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.space(10)
              }
            }
          }
        }
      }
      Text {
        width: parent.width
        text: panel.current ? panel.current.title : ""
        textFormat: Text.PlainText
        elide: Text.ElideMiddle
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        color: panel.ink
        opacity: 0.8
      }
    }
  }
}
