import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  property var shell: null
  property var manifest: null
  property bool opened: false
  property string editing: ""
  property double originalTime: 0
  property bool calendar: false
  property string errorText: ""
  readonly property int gap: Style.space(8)
  readonly property int rowHeight: Math.max(Style.space(36), Style.font.heading + gap * 2)
  readonly property color ink: Commons.Color.menu.text
  readonly property color accent: Commons.Color.menu.border
  readonly property color background: Commons.Color.menu.background
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function setDay(offset) {
    var d = new Date()
    d.setDate(d.getDate() + offset)
    day.text = Qt.formatDate(d, "dd.MM.yyyy")
    errorText = ""
  }

  function open(payloadJson) {
    if (save.running) return
    opened = true
    var record = JSON.parse(payloadJson || "{}")
    editing = record.unit || ""
    originalTime = Number(record.at || 0) * 1000
    calendar = !!editing
    errorText = ""
    delay.text = ""
    message.text = record.message || ""
    var d = new Date(editing ? originalTime : Date.now() + 3600000)
    day.text = Qt.formatDate(d, "dd.MM.yyyy")
    clock.text = Qt.formatTime(d, "HH:mm")
    Qt.callLater(function() { if (root.editing) { message.forceActiveFocus(); message.cursorPosition = message.length } else delay.forceActiveFocus() })
  }

  function close() { opened = false }
  function dismiss() {
    close()
    if (shell) shell.hide(manifest ? manifest.id : "omarchy.reminders")
  }
  function toggle() { if (opened) dismiss(); else open("{}") }

  function submit() {
    if (save.running) return
    var at = 0
    if (calendar) {
      var parts = day.text.split(".")
      var hm = clock.text.split(":")
      var d = new Date(+parts[2], +parts[1] - 1, +parts[0], +hm[0], +hm[1])
      if (Qt.formatDateTime(d, "dd.MM.yyyy HH:mm") === day.text + " " + clock.text)
        at = d.getTime()
      if (editing && at === Math.floor(originalTime / 60000) * 60000) at = originalTime
    } else if (/^[0-9]{1,7}$/.test(delay.text)) {
      at = Date.now() + Number(delay.text) * 60000
    }
    if (!(at > Date.now())) {
      errorText = strings.t("invalid")
      return
    }
    errorText = ""
    save.command = ["/usr/bin/python3", Quickshell.env("HOME") + "/.local/lib/kuraeow.reminders/remind.py"].concat(editing ? ["edit", editing] : ["create"], [String(Math.floor(at / 1000)), message.text])
    save.running = true
  }

  Process {
    id: save
    onExited: function(code) {
      if (code === 0) root.dismiss()
      else root.errorText = strings.t("error")
    }
  }

  component Action: Rectangle {
    id: action
    required property string label
    property bool selected: false
    signal pressed()
    height: root.rowHeight
    radius: Style.cornerRadius
    color: selected ? root.accent : Qt.alpha(root.ink, pointer.containsMouse ? 0.16 : 0.07)
    Text {
      anchors.centerIn: parent
      text: action.label
      textFormat: Text.PlainText
      color: action.selected ? root.background : root.ink
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.heading
    }
    MouseArea {
      id: pointer
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: action.pressed()
    }
  }

  component Field: TextInput {
    id: input
    property string hint: ""
    height: root.rowHeight
    padding: root.gap
    verticalAlignment: TextInput.AlignVCenter
    selectByMouse: true
    clip: true
    color: root.ink
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.heading
    onTextEdited: root.errorText = ""
    Rectangle {
      anchors.fill: parent
      z: -1
      radius: Style.cornerRadius
      color: Qt.alpha(root.ink, 0.05)
      border.color: input.activeFocus ? root.accent : Qt.alpha(root.ink, 0.18)
    }
    Text {
      anchors.left: parent.left
      anchors.leftMargin: root.gap
      anchors.verticalCenter: parent.verticalCenter
      visible: !input.text && !input.preeditText
      text: input.hint
      textFormat: Text.PlainText
      color: root.ink
      opacity: 0.6
      font: input.font
    }
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-reminders"
    Rectangle { anchors.fill: parent; color: Commons.Color.menu.scrim }
    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }
    BorderSurface {
      id: card
      anchors.centerIn: parent
      width: Math.min(Style.space(410), panel.width - 2 * Style.gapsOut)
      height: form.implicitHeight + contentTopInset + contentBottomInset
      radius: Style.cornerRadius
      color: root.background
      borderSpec: Border.surfaceSpec("menu", "border", root.accent, Style.space(2))
      padding: Style.spacing.panelPadding
      MouseArea { anchors.fill: parent; onClicked: {} }
      Column {
        id: form
        x: card.contentLeftInset
        y: card.contentTopInset
        width: card.width - card.contentLeftInset - card.contentRightInset
        spacing: root.gap
        enabled: !save.running
        Keys.onEscapePressed: root.dismiss()
        Row {
          spacing: root.gap
          Action {
            width: (form.width - root.gap) / 2
            label: strings.t("delay")
            selected: !root.calendar
            onPressed: { root.calendar = false; root.errorText = ""; delay.forceActiveFocus() }
          }
          Action {
            width: (form.width - root.gap) / 2
            label: strings.t("date")
            selected: root.calendar
            onPressed: { root.calendar = true; root.errorText = ""; day.forceActiveFocus(); day.selectAll() }
          }
        }
        Field {
          id: delay
          width: form.width
          visible: !root.calendar
          hint: I18n.t("reminders.minutesPrompt")
          validator: RegularExpressionValidator { regularExpression: /[0-9]{0,7}/ }
          onAccepted: message.forceActiveFocus()
          KeyNavigation.tab: message
          Keys.onRightPressed: function(event) {
            if (text.length) { event.accepted = false; return }
            root.calendar = true
            day.forceActiveFocus()
            day.selectAll()
          }
        }
        Row {
          visible: root.calendar
          spacing: root.gap
          Field {
            id: day
            width: (form.width - root.gap) * 0.62
            inputMask: "99.99.9999;_"
            onAccepted: { clock.forceActiveFocus(); clock.selectAll() }
            KeyNavigation.tab: clock
          }
          Field {
            id: clock
            width: (form.width - root.gap) * 0.38
            inputMask: "99:99;_"
            onAccepted: message.forceActiveFocus()
            KeyNavigation.tab: message
          }
        }
        Row {
          visible: root.calendar
          spacing: root.gap
          Repeater {
            model: [strings.t("today"), strings.t("tomorrow")]
            Action {
              required property int index
              required property string modelData
              label: modelData
              width: (form.width - root.gap) / 2
              onPressed: { root.setDay(index); clock.forceActiveFocus(); clock.selectAll() }
            }
          }
        }
        Field {
          id: message
          width: form.width
          hint: I18n.t("reminders.messagePrompt")
          maximumLength: 1024
          onAccepted: root.submit()
          KeyNavigation.tab: root.calendar ? day : delay
        }
        Text {
          visible: !!root.errorText
          text: root.errorText
          color: root.ink
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.heading
        }
        Action { width: form.width; label: strings.t(root.editing ? "update" : "save"); selected: true; onPressed: root.submit() }
      }
    }
  }
}
