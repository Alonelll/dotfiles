import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

// Zeigt die GPU-Temperatur der NVIDIA-Karte in der Leiste.
// Fragt alle 3 Sekunden nvidia-smi ab. Ist keine NVIDIA-GPU aktiv
// (z. B. supergfxctl im Integrated-Modus), blendet sich das Widget aus.
// Ab 80 °C wird es in der Warnfarbe angezeigt. Klick öffnet nvtop.
BarWidget {
  id: root
  moduleName: "raheem.gpu-temp"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property int warnTemp: 80

  property bool available: false
  property int temp: 0
  property int fan: 0
  property real power: 0
  property int util: 0
  property int memUsed: 0
  property int memTotal: 0

  visible: available

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function num(s) {
    const v = parseFloat(String(s).trim())
    return isFinite(v) ? v : NaN
  }

  // Erwartet eine Zeile: temp, fan, power, util, mem.used, mem.total
  function parse(text) {
    const line = String(text).split("\n")[0].slice(0, 200)
    const f = line.split(",").map(root.num)
    if (f.length < 6 || isNaN(f[0])) {
      root.available = false
      return
    }
    root.temp = Math.round(f[0])
    root.fan = isNaN(f[1]) ? 0 : Math.round(f[1])
    root.power = isNaN(f[2]) ? 0 : f[2]
    root.util = isNaN(f[3]) ? 0 : Math.round(f[3])
    root.memUsed = isNaN(f[4]) ? 0 : Math.round(f[4])
    root.memTotal = isNaN(f[5]) ? 0 : Math.round(f[5])
    root.available = true
  }

  Process {
    id: smi
    command: ["nvidia-smi",
              "--query-gpu=temperature.gpu,fan.speed,power.draw,utilization.gpu,memory.used,memory.total",
              "--format=csv,noheader,nounits"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parse(text)
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) root.available = false
    }
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!smi.running) smi.running = true
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: String.fromCodePoint(0xf08ae) + " " + root.temp + "°"
    active: root.temp >= root.warnTemp
    tooltipText: strings.t("tooltip")
      .arg(root.temp)
      .arg(root.fan)
      .arg(I18n.formatNumber(root.power, 0))
      .arg(root.util)
      .arg(I18n.formatNumber(root.memUsed / 1024, 1))
      .arg(I18n.formatNumber(root.memTotal / 1024, 1))
    onPressed: function(mouseButton) {
      root.bar.run("omarchy-launch-floating-terminal-with-presentation nvtop")
    }
  }
}
