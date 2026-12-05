-- =====================================================================
--  EIGENE TASTENKÜRZEL
-- =====================================================================
--  Alle aktuellen Kürzel anzeigen:  omarchy menu keybindings --print
--
--  Neues Kürzel:        o.bind("SUPER + SHIFT + R", "SSH", "foot -e ssh server")
--  Kürzel ersetzen:     o.rebind("SUPER + SPACE", "Menü", "omarchy-menu toggle root")
--  Kürzel entfernen:    hl.unbind("SUPER + SHIFT + B")
-- =====================================================================


-- ---------------------------------------------------------------------
--  Medientasten auf F7-F11
-- ---------------------------------------------------------------------
o.bind("F7",  "Previous track", "omarchy-shell media previous",      { locked = true })
o.bind("F8",  "Next track",     "omarchy-shell media next",          { locked = true })
o.bind("F9",  "Play/Pause",     "omarchy-shell media playPause",     { locked = true })
o.bind("F10", "Volume down",    "omarchy-audio-output-volume lower", { locked = true, repeating = true })
o.bind("F11", "Volume up",      "omarchy-audio-output-volume raise", { locked = true, repeating = true })


-- ---------------------------------------------------------------------
--  Workspaces 1-9 und 0 (= Workspace 10)
-- ---------------------------------------------------------------------
--  Feste Verteilung auf die Monitore steht in monitors.lua:
--    ASUS Mitte: 1 2 3 0  |  LG links: 4 5 6  |  LG rechts: 7 8 9
--
--  SUPER + Zahl               → zu diesem Workspace springen
--  SUPER + SHIFT + Zahl       → Fenster dorthin verschieben (und mitgehen)
--  SUPER + SHIFT + ALT + Zahl → Fenster dorthin verschieben (hier bleiben)
--
--  (code:10 = Taste 1 … code:19 = Taste 0, funktioniert mit jedem Layout)
for workspace = 1, 10 do
  local key = "code:" .. (workspace + 9)
  local ws  = tostring(workspace)

  o.rebind("SUPER + " .. key,               "Switch to workspace " .. workspace,              hl.dsp.focus({ workspace = ws }))
  o.rebind("SUPER + SHIFT + " .. key,       "Move window to workspace " .. workspace,         hl.dsp.window.move({ workspace = ws, follow = true }))
  o.rebind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. workspace, hl.dsp.window.move({ workspace = ws, follow = false }))
end


-- ---------------------------------------------------------------------
--  Fenster mit Pfeiltasten auf den Nachbarmonitor schieben
-- ---------------------------------------------------------------------
--  SUPER + SHIFT + CTRL + ←/→  → Fenster auf linken/rechten Monitor (Omarchy-Standard)
--  SUPER + SHIFT + ALT  + ←/→  → dasselbe (statt "ganzen Workspace verschieben",
--                                das würde die feste Aufteilung durcheinanderbringen)
--  Das Fenster landet auf dem Workspace, der dort gerade sichtbar ist.
for _, dir in ipairs({ { "LEFT", "l", "left" }, { "RIGHT", "r", "right" }, { "UP", "u", "up" }, { "DOWN", "d", "down" } }) do
  o.rebind("SUPER + SHIFT + ALT + " .. dir[1], "Move window to " .. dir[3] .. " monitor", o.workspaces.move_window_to_monitor(dir[2]))
end


-- ---------------------------------------------------------------------
--  Fensterübersicht (wie Mission Control), auch minimierte Fenster
-- ---------------------------------------------------------------------
o.bind("SUPER + D", "Window overview", "omarchy-shell shell summon raheem.overview '{}'")
