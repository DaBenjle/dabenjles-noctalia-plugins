--!nonstrict
-- Hyprland Zoom bar widget. Each instance zooms the monitor its own bar is on
-- (barWidget.outputName()), not the focused one, so every bar controls its monitor.
--
-- Click opens a dropdown of clean scales (panel.luau); scroll steps through them
-- (lib/scales.luau); right-click resets. The label comes from the scales service.luau
-- publishes, read from hyprctl.
-- Keybinds can drive it over IPC; `focused` picks the widget on the focused monitor:
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused in
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused out
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused reset
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused menu

local scales = require("./lib/scales.luau")
local monitors = require("./lib/monitors.luau")
local zoom = require("./lib/zoom.luau")

local PANEL = "dabenjle/hyprland_zoom:menu"
-- State key naming the monitor the dropdown was opened for (panels get no context
-- when a widget toggles them).
local MENU_OUTPUT = "menu_output"

local glyph = noctalia.getConfig("glyph")
local showAt1x = noctalia.getConfig("show_label_at_1x")

-- What the widget currently shows, so render() only touches it when that changes.
local shown = nil
local glyphSet = false

-- Show this monitor's scale from a { [connector] = k } map (the published state when
-- nil). Returns false when there is no scale for this monitor yet; the label is left
-- as it is then, so a gap in the data never blanks it.
local function render(map)
	local name = barWidget.outputName()
	map = map or noctalia.state.get(monitors.KEY)
	local k = name and type(map) == "table" and map[name]
	if k == nil then
		return false
	end
	local key = `{name}={k}`
	if key == shown then
		return true
	end
	shown = key
	local label = scales.format(k) .. "x"
	barWidget.setText((k == scales.STEP and not showAt1x) and "" or label)
	barWidget.setTooltip({
		{ key = name, value = label },
		{ key = noctalia.tr("tooltip.hint"), value = "" },
	})
	return true
end

noctalia.state.watch(monitors.KEY, function(map)
	render(map)
end)
zoom.onPublish = render

local function step(direction)
	zoom.withMonitor(barWidget.outputName(), function(mon)
		zoom.step(mon, direction)
	end)
end

local function reset()
	zoom.withMonitor(barWidget.outputName(), zoom.reset)
end

local function openMenu()
	local name = barWidget.outputName()
	if name ~= nil then
		noctalia.state.set(MENU_OUTPUT, name)
		noctalia.togglePanel(PANEL)
	end
end

-- Changing a monitor's scale makes Noctalia rebuild that monitor's bar, so this widget
-- often starts fresh. state.watch only fires when the scales change, so re-render on a
-- timer too, and fetch the scales here if nothing has published them yet.
function update()
	noctalia.setUpdateInterval(1000)
	if not glyphSet then
		barWidget.setGlyph(glyph)
		glyphSet = true
	end
	if not render() then
		monitors.refresh()
	end
end

function onClick()
	openMenu()
end

function onScroll(axis, steps, startsGesture)
	-- One step per gesture: each change reconfigures the monitor, so a flick of the
	-- wheel shouldn't skip several scales.
	if axis ~= "vertical" or not startsGesture then
		return
	end
	step(steps < 0 and 1 or -1)
end

function onRightClick()
	reset()
end

function onIpc(event)
	if event == "in" then
		step(1)
	elseif event == "out" then
		step(-1)
	elseif event == "reset" then
		reset()
	elseif event == "menu" then
		openMenu()
	end
end
