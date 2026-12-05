-- Change the default Omarchy look'n'feel.

-- https://wiki.hypr.land/Configuring/Basics/Variables/#general
-- hl.config({
--   general = {
--     -- No gaps between windows or borders.
--     gaps_in = 0,
--     gaps_out = 0,
--     border_size = 0,
--
--     -- Change to niri-like side-scrolling layout.
--     layout = "scrolling",
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
hl.config({
	decoration = {
		-- Use round window corners.
		rounding = 8,

		-- Dim unfocused windows (0.0 = no dim, 1.0 = fully dimmed).
		dim_inactive = true,
		dim_strength = 0.15,
	},
})

-- https://wiki.hypr.land/Configuring/Basics/Variables/#animations
-- hl.config({
-- 	animations = {
-- 		-- Disable all animations.
-- 		enabled = false,
-- 	},
-- })

-- Snappy but smooth workspace switch (disabled by default in Omarchy).
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
hl.curve("wsSnap", { type = "bezier", points = { { 0.1, 0.9 }, { 0.2, 1 } } })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2.2, bezier = "wsSnap", style = "slidefade 15%" })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#layout
-- hl.config({
--   layout = {
--     -- Avoid overly wide single-window layouts on wide screens.
--     single_window_aspect_ratio = { 1, 1 },
--   },
-- })

-- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
-- hl.config({
--   scrolling = {
--     -- See only one column per screen instead of two.
--     column_width = 0.97,
--   },
-- })

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.

-- Outer window gap matches the floating bar's 12px gap (raheem.bar).
hl.config({
	general = {
		gaps_out = 12,
	},
})

-- Fensterübersicht (raheem.overview) animiert sich selbst
hl.layer_rule({ match = { namespace = "raheem-overview" }, no_anim = true, animation = "none" })
