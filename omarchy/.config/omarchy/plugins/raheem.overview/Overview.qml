import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A Mission Control style overview across every screen, with two views:
//   current - each screen shows the windows of its active workspace, and the
//             ones minimized from it
//   all     - each screen shows every window of its workspaces, grouped by
//             workspace
// Summoning it opens the current view, summoning again switches to all, and
// once more closes it; Tab switches between the two. Windows fly from where
// they are into the grid and back. Enter or a click brings a window forward
// (a minimized one comes back to the workspace in front of the user), Delete
// or a middle click closes it, and a click anywhere else closes the overview.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // Whether the overview is open, as the shell sees it. It stays on screen
  // while it animates out after this turns false.
  property bool opened: false
  property bool surfacesShown: false
  property real progress: 0
  readonly property bool settled: root.opened && root.progress === 1

  property string mode: "current"
  property string selectedAddress: ""
  property bool cursorActive: false
  property string focusedScreen: ""
  property var frozenWindows: []

  readonly property string minimizedWorkspace: "special:minimized"
  readonly property string pluginId: (root.manifest && root.manifest.id) || "raheem.overview"

  property color foreground: Commons.Color.menu.text
  // Hovered card: the theme accent, the lighter colour; the rest: muted.
  property color activeBorder: Commons.Color.accent
  property color border: Commons.Color.muted
  property color scrim: Commons.Color.menu.scrim
  property color cardBackground: Commons.Color.menu.background
  property color selectedBackground: Commons.Color.menu.selectedBackground
  property color selectedText: Commons.Color.menu.selectedText
  // The close button turns this colour under the pointer.
  property color urgent: Commons.Color.urgent
  readonly property int cornerRadius: Style.cornerRadius
  property string fontFamily: Style.font.menuFamily

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function monitorNameOfWorkspace(id) {
    var workspaces = Hyprland.workspaces.values
    for (var i = 0; i < workspaces.length; i++) {
      if (workspaces[i].id === id && workspaces[i].monitor) return String(workspaces[i].monitor.name)
    }
    return ""
  }

  // The workspace a minimized window came from, from the tag Omarchy's
  // minimize command leaves on it.
  function minimizedFrom(ipc) {
    var tags = ipc && ipc.tags ? ipc.tags : []
    for (var i = 0; i < tags.length; i++) {
      var match = /^omarchy-minimized-from-(\d+)\*?$/.exec(String(tags[i]))
      if (match) return parseInt(match[1])
    }
    return -1
  }

  function hasTag(ipc, tag) {
    var tags = ipc && ipc.tags ? ipc.tags : []
    for (var i = 0; i < tags.length; i++) {
      if (String(tags[i]).replace(/\*$/, "") === tag) return true
    }
    return false
  }

  // Every window, with the screen and workspace it belongs to and where it
  // sits. Built only while open, so thumbnails stop capturing once it closes.
  readonly property var liveWindows: {
    if (!root.opened) return []
    var toplevels = Hyprland.toplevels.values
    var out = []
    for (var i = 0; i < toplevels.length; i++) {
      var hypr = toplevels[i]
      var wayland = hypr.wayland
      if (!wayland) continue
      var workspace = hypr.workspace
      var name = workspace ? String(workspace.name) : ""
      var minimized = name === root.minimizedWorkspace
      // Other special workspaces (the scratchpad) stay out, as do dialogs,
      // which belong to their parent's window unless they were minimized.
      if (!minimized && name.indexOf("special:") === 0) continue
      if (wayland.parent && !minimized) continue
      var ipc = hypr.lastIpcObject || {}
      var monitor = hypr.monitor
      var workspaceId = workspace ? workspace.id : -1
      var screenName = monitor ? String(monitor.name) : root.focusedScreen
      if (minimized) {
        // A minimized window belongs with the workspace it left, or else
        // with the screen the overview opened on.
        workspaceId = root.minimizedFrom(ipc)
        screenName = (workspaceId >= 0 && root.monitorNameOfWorkspace(workspaceId)) || root.focusedScreen
      }
      var onScreen = !minimized && !!monitor && !!monitor.activeWorkspace && !!workspace
        && monitor.activeWorkspace.id === workspace.id
      out.push({
        wayland: wayland,
        address: String(hypr.address || ""),
        title: String(wayland.title || hypr.title || ""),
        appId: String(wayland.appId || ""),
        screenName: screenName,
        workspaceId: workspaceId,
        minimized: minimized,
        onScreen: onScreen && !!ipc.at && !!ipc.size,
        terminal: root.hasTag(ipc, "terminal"),
        at: ipc.at || [0, 0],
        size: ipc.size || [0, 0]
      })
    }
    out.sort(function(a, b) {
      if (a.minimized !== b.minimized) return a.minimized ? 1 : -1
      return a.title.localeCompare(b.title)
    })
    return out
  }

  // While it animates out the grid holds still, even as a restored window
  // moves to another workspace underneath it.
  readonly property var windows: root.opened ? root.liveWindows : root.frozenWindows

  readonly property var byAddress: {
    var map = {}
    for (var i = 0; i < root.windows.length; i++) map[root.windows[i].address] = root.windows[i]
    return map
  }

  function activeWorkspaceOn(screenName) {
    var monitors = Hyprland.monitors.values
    for (var i = 0; i < monitors.length; i++) {
      if (String(monitors[i].name) === screenName && monitors[i].activeWorkspace) return monitors[i].activeWorkspace.id
    }
    return -1
  }

  // The windows a screen shows, as sections: one, without a heading, for the
  // current view; one per workspace, the active one first, for all.
  function sectionsOn(screenName) {
    var active = root.activeWorkspaceOn(screenName)
    var isFocused = screenName === root.focusedScreen
    var groups = {}
    var ids = []
    for (var i = 0; i < root.windows.length; i++) {
      var w = root.windows[i]
      if (w.screenName !== screenName) continue
      if (root.mode === "current") {
        // Minimized windows whose workspace is unknown would be lost
        // otherwise, so the screen it opened on keeps them.
        var homeless = w.minimized && w.workspaceId < 0
        if (w.workspaceId !== active && !(homeless && isFocused)) continue
      }
      var key = root.mode === "current" ? 0 : w.workspaceId
      if (!groups[key]) { groups[key] = []; ids.push(key) }
      groups[key].push(w.address)
    }
    ids.sort(function(a, b) {
      if (a === active) return -1
      if (b === active) return 1
      if (a < 0) return 1
      if (b < 0) return -1
      return a - b
    })
    return ids.map(function(id) {
      var label = ""
      if (root.mode === "all") {
        label = id < 0 ? strings.t("minimized") : strings.t("workspace").arg(id)
        if (id === active) label = strings.t("current").arg(label)
      }
      return { label: label, addresses: groups[id] }
    })
  }

  NumberAnimation {
    id: progressAnimation
    target: root
    property: "progress"
    easing.type: Easing.OutCubic
    onFinished: root.settle()
  }

  function animateTo(value, ms) {
    progressAnimation.stop()
    progressAnimation.from = root.progress
    progressAnimation.to = value
    progressAnimation.duration = Style.duration(ms)
    if (progressAnimation.duration <= 0) {
      root.progress = value
      root.settle()
    } else {
      progressAnimation.start()
    }
  }

  // Once out, the surfaces go and the shell learns it is closed.
  function settle() {
    if (root.opened || root.progress > 0) return
    root.surfacesShown = false
    root.frozenWindows = []
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
  }

  // A summon while open moves on: from the current view to all, then shut.
  function open(payloadJson) {
    if (root.opened) {
      if (root.mode === "current") root.setMode("all")
      else root.close()
      return
    }
    var monitor = Hyprland.focusedMonitor
    root.focusedScreen = monitor ? String(monitor.name) : ""
    Hyprland.refreshToplevels()
    root.mode = "current"
    root.cursorActive = true
    root.opened = true
    root.selectedAddress = ""
    if (!root.surfacesShown) root.progress = 0
    root.surfacesShown = true
    // One turn for the surfaces to map, so the first frame starts from the
    // windows' own places.
    Qt.callLater(function() { if (root.opened) root.animateTo(1, 260) })
  }

  function close() {
    if (!root.opened) return
    // The terminal's own question is answered with no, so the window isn't
    // left waiting behind the overview.
    if (root.confirmAddress) root.answerConfirm(false)
    root.pendingClose = ""
    pendingCloseTimer.stop()
    root.frozenWindows = root.liveWindows
    root.opened = false
    root.animateTo(0, 170)
  }

  function dismiss() {
    root.close()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open("{}")
  }

  function setMode(next) {
    root.mode = next
  }

  function iconFor(appId) {
    var entry = appId ? DesktopEntries.heuristicLookup(appId) : null
    var candidates = [entry ? entry.icon : "", appId, appId.toLowerCase()]
    for (var i = 0; i < candidates.length; i++) {
      if (!candidates[i]) continue
      var path = Quickshell.iconPath(candidates[i], true)
      if (path.length > 0) return path
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  function hyprAddress(window) {
    var address = String(window.address || "").trim()
    if (address && address.indexOf("0x") !== 0) address = "0x" + address
    return /^0x[0-9a-f]+$/i.test(address) ? address : ""
  }

  // Same steps the dock takes: a minimized window first comes back to the
  // workspace in front of the user, then it is focused and raised.
  function activate(window) {
    if (!window) return
    var address = root.hyprAddress(window)
    var wayland = window.wayland
    var minimized = window.minimized
    root.close()
    if (!address) {
      wayland.activate()
      return
    }
    var target = "window = \"address:" + address + "\""
    if (minimized) {
      var monitor = Hyprland.focusedMonitor
      var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
      if (workspace >= 1)
        Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspace + "\", " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
  }

  // A terminal with something still running asks before it closes, in a
  // dialog inside its own window, which the overview covers. So when a
  // terminal is still there a moment after being asked to close, the overview
  // asks instead and passes the answer on to it as keys: Escape for no, Tab
  // and Enter (from Cancel over to Close) for yes.
  property string pendingClose: ""
  property string confirmAddress: ""
  property string confirmChoice: "close"

  Timer {
    id: pendingCloseTimer
    interval: 450
    onTriggered: {
      var address = root.pendingClose
      root.pendingClose = ""
      if (!root.opened || !address || !root.byAddress[address]) return
      root.confirmChoice = "close"
      root.confirmAddress = address
    }
  }

  Timer {
    id: confirmEnterTimer
    property string target: ""
    interval: 120
    onTriggered: root.sendKey(target, "Return")
  }

  // The window answered or went on its own: the question goes with it.
  onByAddressChanged: {
    if (root.confirmAddress && !root.byAddress[root.confirmAddress]) root.confirmAddress = ""
  }

  function sendKey(address, key) {
    if (!address) return
    Hyprland.dispatch("hl.dsp.send_shortcut({ mods = \"\", key = \"" + key + "\", window = \"address:" + address + "\" })")
  }

  function answerConfirm(closeIt) {
    var address = root.hyprAddress({ address: root.confirmAddress })
    root.confirmAddress = ""
    if (!address) return
    if (closeIt) {
      root.sendKey(address, "Tab")
      confirmEnterTimer.target = address
      confirmEnterTimer.restart()
    } else {
      root.sendKey(address, "Escape")
    }
  }

  function closeWindow(window) {
    if (!window || !window.wayland || root.confirmAddress) return
    window.wayland.close()
    if (window.terminal && root.hyprAddress(window)) {
      root.pendingClose = window.address
      pendingCloseTimer.restart()
    }
  }

  // Keyboard moves on the screen it opened on: left and right in reading
  // order, up and down to the nearest card above or below.
  function navigate(direction, layout) {
    var order = layout.order
    if (order.length === 0) return
    root.cursorActive = true
    var index = order.indexOf(root.selectedAddress)
    if (index < 0) {
      root.selectedAddress = order[0]
      return
    }
    if (direction === "left" || direction === "right") {
      var step = direction === "left" ? -1 : 1
      root.selectedAddress = order[(index + step + order.length) % order.length]
      return
    }
    var from = layout.slots[root.selectedAddress]
    var best = ""
    var bestScore = Infinity
    for (var i = 0; i < order.length; i++) {
      var slot = layout.slots[order[i]]
      var dy = slot.y - from.y
      if (direction === "up" ? dy >= -1 : dy <= 1) continue
      var score = Math.abs(dy) * 4 + Math.abs(slot.x - from.x)
      if (score < bestScore) { bestScore = score; best = order[i] }
    }
    if (best) root.selectedAddress = best
  }

  function lerp(from, to, t) {
    return from + (to - from) * t
  }

  Variants {
    model: root.surfacesShown ? Quickshell.screens : []

    PanelWindow {
      id: surface
      required property var modelData

      readonly property string screenName: String(modelData.name)
      readonly property bool isFocused: screenName === root.focusedScreen
      readonly property var sections: root.sectionsOn(screenName)
      readonly property bool grouped: root.mode === "all"

      screen: modelData
      color: "transparent"
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "raheem-overview"
      WlrLayershell.keyboardFocus: isFocused ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      readonly property real gap: Style.space(28)
      readonly property real labelHeight: Style.font.body + Style.space(14)
      readonly property real headerHeight: grouped ? Style.font.subtitle + Style.space(18) : 0
      readonly property real sectionGap: grouped ? Style.space(30) : 0

      // The largest 16:10 card at which every section fits on the screen, and
      // where each card and heading goes. A short row is centred.
      readonly property var layout: {
        var areaWidth = width - Style.space(160)
        var areaHeight = height - Style.space(230)
        var widest = 0
        for (var s = 0; s < sections.length; s++) widest = Math.max(widest, sections[s].addresses.length)
        var cardWidth = Style.space(560)
        var columns = 1
        var total = 0
        for (; ; cardWidth *= 0.96) {
          columns = Math.max(1, Math.min(Math.max(1, widest), Math.floor((areaWidth + gap) / (cardWidth + gap))))
          var cell = cardWidth / 1.6 + labelHeight
          total = 0
          for (var t = 0; t < sections.length; t++) {
            var rows = Math.ceil(sections[t].addresses.length / columns)
            total += headerHeight + rows * cell + (rows - 1) * gap
          }
          total += sectionGap * Math.max(0, sections.length - 1)
          if (total <= areaHeight || cardWidth < Style.space(110)) break
        }
        var thumbHeight = cardWidth / 1.6
        var cellHeight = thumbHeight + labelHeight
        var y = Math.max(Style.space(100), (height - total) / 2 + Style.space(10))
        var slots = {}
        var headers = []
        var order = []
        for (var k = 0; k < sections.length; k++) {
          var section = sections[k]
          var count = section.addresses.length
          // A heading lines up with the left edge of its section's first row.
          var firstRow = Math.min(columns, count)
          if (grouped) headers.push({ label: section.label, y: y, x: (width - (firstRow * cardWidth + (firstRow - 1) * gap)) / 2 })
          y += headerHeight
          for (var i = 0; i < count; i++) {
            var row = Math.floor(i / columns)
            var inRow = Math.min(columns, count - row * columns)
            var rowWidth = inRow * cardWidth + (inRow - 1) * gap
            slots[section.addresses[i]] = {
              x: (width - rowWidth) / 2 + (i % columns) * (cardWidth + gap),
              y: y + row * (cellHeight + gap)
            }
            order.push(section.addresses[i])
          }
          y += Math.ceil(count / columns) * (cellHeight + gap) - gap + sectionGap
        }
        return { cardWidth: cardWidth, thumbHeight: thumbHeight, slots: slots, headers: headers, order: order }
      }

      // Cards glide to their new size and place when the view changes.
      property real cardWidth: layout.cardWidth
      Behavior on cardWidth {
        enabled: root.settled
        NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
      }
      readonly property real thumbHeight: cardWidth / 1.6

      Rectangle {
        anchors.fill: parent
        color: root.scrim
        opacity: root.progress
      }
      Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.6)
        opacity: root.progress
      }

      // A click beside the cards, on any screen, only closes the overview.
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.dismiss()
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: surface.isFocused

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          var key = Util.readingKey(event)
          var current = root.byAddress[root.selectedAddress]
          if (root.confirmAddress) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_N) {
              root.answerConfirm(false)
            } else if (event.key === Qt.Key_Y) {
              root.answerConfirm(true)
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                       || key === Qt.Key_Left || key === Qt.Key_Right
                       || event.key === Qt.Key_H || event.key === Qt.Key_L) {
              root.confirmChoice = root.confirmChoice === "close" ? "cancel" : "close"
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
              root.answerConfirm(root.confirmChoice === "close")
            }
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            root.dismiss()
          } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            root.setMode(root.mode === "current" ? "all" : "current")
          } else if (key === Qt.Key_Left || event.key === Qt.Key_H) {
            root.navigate("left", surface.layout)
          } else if (key === Qt.Key_Right || event.key === Qt.Key_L) {
            root.navigate("right", surface.layout)
          } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
            root.navigate("up", surface.layout)
          } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
            root.navigate("down", surface.layout)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.activate(current)
          } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) {
            root.closeWindow(current)
          } else {
            return
          }
          event.accepted = true
        }
      }

      // The view's name heads every screen; the active workspace's number
      // in the current view.
      Text {
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Style.space(56)
        text: surface.grouped
          ? strings.t("allWorkspaces")
          : strings.t("workspace").arg(root.activeWorkspaceOn(surface.screenName))
        color: root.foreground
        opacity: root.progress
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
      }

      Repeater {
        model: surface.layout.headers

        delegate: Text {
          required property var modelData
          textFormat: Text.PlainText
          x: modelData.x
          y: modelData.y
          text: modelData.label
          color: root.foreground
          opacity: 0.75 * root.progress
          font.family: root.fontFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
      }

      Repeater {
        // Addresses, so a card lives on while its window's title changes or
        // the view switches, instead of being rebuilt.
        model: ScriptModel { values: surface.layout.order }

        delegate: Item {
          id: card
          required property string modelData

          readonly property var info: root.byAddress[modelData] || null
          readonly property var slot: surface.layout.slots[modelData] || { x: 0, y: 0 }
          readonly property bool hasCursor: root.cursorActive && modelData === root.selectedAddress
          // Under the pointer, the card or its close button; only then, and
          // once the cards have landed, the close button shows.
          readonly property bool hovered: cardArea.containsMouse || closeArea.containsMouse
          readonly property bool showClose: hovered && root.settled
          readonly property real closeSize: Math.max(Style.space(26), Math.min(Style.space(34), surface.thumbHeight * 0.16))

          // The grid place, gliding there when the view changes.
          property real slotX: slot.x
          property real slotY: slot.y
          Behavior on slotX {
            enabled: root.settled
            NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
          }
          Behavior on slotY {
            enabled: root.settled
            NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
          }

          // A card made while the overview opens flies from its window's own
          // place; one that joins an open overview (switching to all) fades in.
          property bool joinedLate: false
          property real appear: 1
          Component.onCompleted: {
            if (root.settled) {
              joinedLate = true
              appearAnimation.start()
            }
          }
          NumberAnimation {
            id: appearAnimation
            target: card
            property: "appear"
            from: 0
            to: 1
            duration: Style.duration(200)
            easing.type: Easing.OutCubic
          }

          // A window in view starts from where it is on its screen; one that
          // isn't grows in place from just under its size.
          readonly property bool flies: !!info && info.onScreen && !joinedLate
          readonly property real fromX: flies ? info.at[0] - surface.modelData.x : slotX
          readonly property real fromY: flies ? info.at[1] - surface.modelData.y : slotY
          readonly property real flightScale: flies
            ? Math.max(info.size[0] / surface.cardWidth, info.size[1] / surface.thumbHeight)
            : 1
          readonly property real p: root.progress

          x: root.lerp(fromX, slotX, p)
          y: root.lerp(fromY, slotY, p)
          width: surface.cardWidth
          height: surface.thumbHeight + surface.labelHeight
          opacity: (flies ? 1 : p) * appear
          // Growing in place, from the centre, for cards that don't fly.
          transform: Scale {
            origin.x: card.width / 2
            origin.y: card.height / 2
            xScale: card.flies ? 1 : (0.95 + 0.05 * card.p) * (0.95 + 0.05 * card.appear)
            yScale: xScale
          }

          // The flight from a window's own place scales from the corner.
          Item {
            width: parent.width
            height: parent.height
            transform: Scale {
              origin.x: 0
              origin.y: 0
              xScale: root.lerp(card.flightScale, 1, card.p)
              yScale: xScale
            }

            Rectangle {
              id: frame
              width: parent.width
              height: surface.thumbHeight
              radius: root.cornerRadius
              color: Qt.rgba(root.cardBackground.r, root.cardBackground.g, root.cardBackground.b, card.flies ? card.p : 1)
              border.width: card.hasCursor ? Math.max(2, Style.space(3)) : Math.max(1, Style.space(1))
              border.color: card.hasCursor ? root.activeBorder : root.border
              clip: true

              ScreencopyView {
                id: thumb
                anchors.fill: parent
                anchors.margins: frame.border.width
                captureSource: card.info ? card.info.wayland : null
                live: true
                paintCursor: false
                constraintSize: Qt.size(surface.layout.cardWidth, surface.layout.thumbHeight)
                opacity: card.info && card.info.minimized ? 0.55 : 1
              }

              // Shown until the first frame arrives, and for windows the
              // compositor has nothing to capture of.
              Image {
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) * 0.4
                height: width
                sourceSize: Qt.size(width, height)
                source: card.info ? root.iconFor(card.info.appId) : ""
                visible: !thumb.hasContent
                asynchronous: true
              }

              Rectangle {
                visible: !!card.info && card.info.minimized
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: Style.space(8)
                // Steps aside for the close button while it shows.
                anchors.rightMargin: card.showClose ? Style.space(16) + card.closeSize : Style.space(8)
                Behavior on anchors.rightMargin { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
                radius: height / 2
                color: root.selectedBackground
                width: badge.implicitWidth + Style.space(16)
                height: badge.implicitHeight + Style.space(6)

                Text {
                  id: badge
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: strings.t("minimized")
                  color: root.selectedText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }

            Row {
              anchors.top: frame.bottom
              anchors.topMargin: Style.space(8)
              anchors.horizontalCenter: parent.horizontalCenter
              width: Math.min(implicitWidth, parent.width)
              spacing: Style.space(6)
              opacity: card.p

              Image {
                width: Style.font.body + Style.space(2)
                height: width
                sourceSize: Qt.size(width, height)
                source: card.info ? root.iconFor(card.info.appId) : ""
                asynchronous: true
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                width: Math.min(implicitWidth, card.width - Style.font.body - Style.space(8))
                text: card.info ? (card.info.title || card.info.appId) : ""
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.bold: card.hasCursor
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          MouseArea {
            id: cardArea
            anchors.fill: parent
            enabled: root.opened
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onEntered: {
              root.cursorActive = true
              root.selectedAddress = card.modelData
            }
            onClicked: function(mouse) {
              if (mouse.button === Qt.MiddleButton) root.closeWindow(card.info)
              else root.activate(card.info)
            }
          }

          // The close button, in the thumbnail's top right corner, shown only
          // while the pointer is over the card.
          Rectangle {
            id: closeButton
            x: card.width - width - Style.space(8)
            y: Style.space(8)
            width: card.closeSize
            height: width
            radius: width / 2
            color: closeArea.containsMouse
              ? root.urgent
              : Qt.rgba(root.cardBackground.r, root.cardBackground.g, root.cardBackground.b, 0.9)
            border.width: Math.max(1, Style.space(1))
            border.color: closeArea.containsMouse ? root.urgent : root.border
            opacity: card.showClose ? 1 : 0
            visible: opacity > 0
            scale: closeArea.pressed ? 0.9 : (card.showClose ? 1 : 0.8)
            Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Style.duration(100) } }

            // The X, drawn as two crossed bars so it stays crisp at any size.
            Repeater {
              model: [45, -45]
              delegate: Rectangle {
                required property real modelData
                anchors.centerIn: parent
                width: closeButton.width * 0.44
                height: Math.max(2, Math.round(closeButton.width * 0.08))
                radius: height / 2
                rotation: modelData
                antialiasing: true
                color: closeArea.containsMouse ? root.cardBackground : root.foreground
              }
            }

            MouseArea {
              id: closeArea
              anchors.fill: parent
              enabled: root.opened && card.showClose
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton
              cursorShape: Qt.PointingHandCursor
              onClicked: root.closeWindow(card.info)
            }
          }
        }
      }

      // While a terminal waits for an answer everything else dims and holds
      // still; a click beside the question answers no.
      Rectangle {
        anchors.fill: parent
        z: 10
        color: Qt.rgba(0, 0, 0, 0.45)
        opacity: root.confirmAddress ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

        MouseArea {
          anchors.fill: parent
          enabled: root.confirmAddress !== ""
          acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
          onClicked: root.answerConfirm(false)
        }
      }

      // The terminal's question, asked over its card on the screen it is on.
      Rectangle {
        id: confirmDialog
        z: 20

        readonly property var slot: root.confirmAddress ? (surface.layout.slots[root.confirmAddress] || null) : null
        readonly property var info: root.confirmAddress ? (root.byAddress[root.confirmAddress] || null) : null
        readonly property real margin: Style.space(24)

        visible: !!slot
        onVisibleChanged: if (visible) confirmAppear.restart()

        width: Math.min(Style.space(440), surface.width - 2 * margin)
        height: confirmContent.implicitHeight + 2 * Style.space(24)
        x: slot ? Math.max(margin, Math.min(surface.width - width - margin, slot.x + surface.cardWidth / 2 - width / 2)) : 0
        y: slot ? Math.max(margin, Math.min(surface.height - height - margin, slot.y + surface.thumbHeight / 2 - height / 2)) : 0
        radius: Math.max(root.cornerRadius, Style.space(10))
        color: root.cardBackground
        border.width: Math.max(1, Style.space(1))
        border.color: root.activeBorder

        ParallelAnimation {
          id: confirmAppear
          NumberAnimation { target: confirmDialog; property: "opacity"; from: 0; to: 1; duration: Style.duration(160); easing.type: Easing.OutCubic }
          NumberAnimation { target: confirmDialog; property: "scale"; from: 0.94; to: 1; duration: Style.duration(160); easing.type: Easing.OutCubic }
        }

        // Clicks on the dialog stay on it.
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Column {
          id: confirmContent
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(24)
          spacing: Style.space(12)

          Row {
            width: parent.width
            spacing: Style.space(8)

            Image {
              width: Style.font.body + Style.space(4)
              height: width
              sourceSize: Qt.size(width, height)
              source: confirmDialog.info ? root.iconFor(confirmDialog.info.appId) : ""
              asynchronous: true
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width - Style.font.body - Style.space(12)
              text: confirmDialog.info ? (confirmDialog.info.title || confirmDialog.info.appId) : ""
              color: root.foreground
              opacity: 0.7
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: strings.t("confirmTitle")
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.subtitle
            font.bold: true
            wrapMode: Text.Wrap
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: strings.t("confirmBody")
            color: root.foreground
            opacity: 0.85
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            wrapMode: Text.Wrap
          }

          Item { width: 1; height: Style.space(4) }

          Row {
            id: confirmButtons
            width: parent.width
            spacing: Style.space(10)

            Repeater {
              model: [
                { choice: "cancel", label: strings.t("cancel") },
                { choice: "close", label: strings.t("confirmClose") }
              ]

              delegate: Rectangle {
                id: confirmButton
                required property var modelData
                readonly property bool selected: root.confirmChoice === modelData.choice
                readonly property bool destructive: modelData.choice === "close"

                width: (confirmButtons.width - confirmButtons.spacing) / 2
                height: buttonLabel.implicitHeight + Style.space(18)
                radius: Math.max(root.cornerRadius, Style.space(8))
                color: buttonArea.containsMouse || selected
                  ? (destructive ? Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.22) : root.selectedBackground)
                  : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.06)
                border.width: selected ? Math.max(2, Style.space(2)) : Math.max(1, Style.space(1))
                border.color: selected ? (destructive ? root.urgent : root.activeBorder) : root.border
                scale: buttonArea.pressed ? 0.97 : 1
                Behavior on color { ColorAnimation { duration: Style.duration(100) } }
                Behavior on scale { NumberAnimation { duration: Style.duration(90) } }

                Text {
                  id: buttonLabel
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: confirmButton.modelData.label
                  color: confirmButton.destructive ? root.urgent : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }

                MouseArea {
                  id: buttonArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onEntered: root.confirmChoice = confirmButton.modelData.choice
                  onClicked: root.answerConfirm(confirmButton.destructive)
                }
              }
            }
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        visible: surface.layout.order.length === 0
        text: strings.t("empty")
        color: root.foreground
        opacity: 0.6 * root.progress
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
      }

      Text {
        textFormat: Text.PlainText
        visible: surface.isFocused
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(40)
        text: surface.grouped ? strings.t("hintAll") : strings.t("hintCurrent")
        color: root.foreground
        opacity: 0.6 * root.progress
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
    }
  }
}
