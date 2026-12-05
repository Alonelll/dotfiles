-- =====================================================================
--  MONITORE & WORKSPACES
-- =====================================================================
--
--   ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
--   │   LG links   │ │ ASUS (Mitte) │ │  LG rechts   │
--   │   4  5  6    │ │  1  2  3  0  │ │   7  8  9    │
--   └──────────────┘ └──────────────┘ └──────────────┘
--
--   SUPER + Zahl              → zu diesem Workspace springen
--   SUPER + SHIFT + Zahl      → Fenster dorthin verschieben (und mitgehen)
--   SUPER + SHIFT + ALT + Zahl→ Fenster dorthin verschieben (hier bleiben)
--   (Taste 0 = Workspace 10. Tastenbelegung: bindings.lua)
--
--   Die Monitore werden über ihre Beschreibung (Hersteller/Modell/Serien-
--   nummer) erkannt, NICHT über den Anschlussnamen (DP-2, HDMI-A-1 …).
--   Die Anschlussnamen ändern sich, je nachdem ob die Intel-iGPU oder die
--   NVIDIA-GPU die Monitore ansteuert, die Beschreibung bleibt gleich.
--
--   Monitore auflisten:  hyprctl monitors all
--   Doku:                https://wiki.hypr.land/Configuring/Basics/Monitors/
-- =====================================================================

local LG_LINKS  = "desc:LG Electronics LG HDR 4K 0x00052A2D"
local ASUS      = "desc:ASUSTek COMPUTER INC XG27ACDNG T3LMAS032868"
local LG_RECHTS = "desc:LG Electronics LG HDR 4K 0x00046138"


-- ---------------------------------------------------------------------
--  1. Monitore
-- ---------------------------------------------------------------------

hl.env("GDK_SCALE", "1")

-- Fallback für jeden anderen Monitor, der eingesteckt wird.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.0 })

hl.monitor({ output = LG_LINKS,  mode = "2560x1440@59.95",  position = "0x0",    scale = 1.0 })
hl.monitor({ output = ASUS,      mode = "2560x1440@359.98", position = "2560x0", scale = 1.0 })
hl.monitor({ output = LG_RECHTS, mode = "2560x1440@59.95",  position = "5120x0", scale = 1.0 })


-- ---------------------------------------------------------------------
--  2. Workspaces fest auf Monitore legen
-- ---------------------------------------------------------------------

-- ASUS Mitte: 1, 2, 3, 0
hl.workspace_rule({ workspace = "1",  monitor = ASUS, persistent = true, default = true })
hl.workspace_rule({ workspace = "2",  monitor = ASUS, persistent = true })
hl.workspace_rule({ workspace = "3",  monitor = ASUS, persistent = true })
hl.workspace_rule({ workspace = "10", monitor = ASUS, persistent = true })

-- LG links: 4, 5, 6
hl.workspace_rule({ workspace = "4",  monitor = LG_LINKS, persistent = true, default = true })
hl.workspace_rule({ workspace = "5",  monitor = LG_LINKS, persistent = true })
hl.workspace_rule({ workspace = "6",  monitor = LG_LINKS, persistent = true })

-- LG rechts: 7, 8, 9
hl.workspace_rule({ workspace = "7",  monitor = LG_RECHTS, persistent = true, default = true })
hl.workspace_rule({ workspace = "8",  monitor = LG_RECHTS, persistent = true })
hl.workspace_rule({ workspace = "9",  monitor = LG_RECHTS, persistent = true })


-- ---------------------------------------------------------------------
--  3. Omarchys "Per-Monitor-Workspaces" abschalten
-- ---------------------------------------------------------------------
-- Omarchy gibt sonst jedem Monitor eigene Workspaces 1-10 (11-20, 21-30 …)
-- und nummeriert bei jedem Reload um. Das würde die feste Verteilung oben
-- kaputt machen.
o.workspaces.reconcile = function() end
