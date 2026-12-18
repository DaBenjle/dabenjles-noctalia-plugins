--!nonstrict
-- Hyprland Zoom bar widget. Each instance zooms the monitor its own bar is on
-- (barWidget.outputName()), not the focused one, so every bar controls its monitor.
--
-- Scroll up/down steps through clean scales (see lib/scales.luau); right-click resets.
-- The label comes from the scales service.luau publishes, read from hyprctl.
-- Keybinds can drive it over IPC; `focused` picks the widget on the focused monitor:
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused in
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused out
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused reset

local scales = require("./lib/scales.luau")
local monitors = require("./lib/monitors.luau")

local glyph = noctalia.getConfig("glyph")
local showAt1x = noctalia.getConfig("show_label_at_1x")
local minScale = noctalia.getConfig("min_scale")
local minLogical = noctalia.getConfig("min_logical_size")
local resetScales = noctalia.getConfig("reset_scales") or {}

-- One hyprctl round trip at a time, so a fast scroll can't race itself.
local busy = false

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

-- Show a scale for this monitor now, before Hyprland reports it: Hyprland applies a
-- monitor rule a moment after `hyprctl keyword` returns, so reading it back right away
-- gives the old scale. The service's next refresh confirms it.
local function publishScale(name, k)
	local map = {}
	for output, value in noctalia.state.get(monitors.KEY) or {} do
		map[output] = value
	end
	map[name] = k
	monitors.publishMap(map)
	render(map)
end

local function fail(message)
	busy = false
	noctalia.notifyError(noctalia.tr("error.title"), noctalia.tr("error.failed", { message = message }))
end

-- Look up this widget's monitor in `hyprctl -j monitors`, then call fn(monitor).
local function withMonitor(fn)
	local name = barWidget.outputName()
	if name == nil or busy then
		return
	end
	busy = true
	local started = monitors.fetch(function(list)
		monitors.publish(list)
		for _, mon in list do
			if mon.name == name then
				fn(mon)
				return
			end
		end
		busy = false
		noctalia.notifyError(noctalia.tr("error.title"), noctalia.tr("error.no_monitor", { output = name }))
	end, fail)
	if not started then
		fail("could not start hyprctl")
	end
end

-- Run the hyprctl command that changes something (it prints "ok" on success). On
-- success, show `newScale` (a scale string; nil when unknown, as for a reload).
local function apply(name, args, newScale)
	local argv = { "hyprctl" }
	for _, arg in args do
		table.insert(argv, arg)
	end
	local started = noctalia.runAsync(argv, function(res)
		local out = noctalia.string.trim(res.stdout or "")
		if res.timedOut or res.exitCode ~= 0 or out ~= "ok" then
			fail(noctalia.string.trim((res.stderr or "") ~= "" and res.stderr or out))
			return
		end
		busy = false
		local value = newScale and tonumber(newScale)
		if value ~= nil then
			publishScale(name, scales.toK(value))
		end
	end)
	if not started then
		fail("could not start hyprctl")
	end
end

local function zoom(direction)
	withMonitor(function(mon)
		local candidates = scales.candidates(mon.width, mon.height, minScale, minLogical)
		local target = scales.step(candidates, scales.toK(mon.scale), direction)
		if target == nil then
			busy = false -- already at the end of the range
			return
		end
		local scale = scales.format(target)
		apply(mon.name, { "keyword", "monitor", scales.rule(mon, scale) }, scale)
	end)
end

local function reset()
	withMonitor(function(mon)
		local scale = scales.resetScale(resetScales, mon.name, mon.description or "")
		if scale ~= nil then
			apply(mon.name, { "keyword", "monitor", scales.rule(mon, scale) }, scale)
		else
			-- No configured scale: let Hyprland re-apply its config. The service refreshes
			-- on Hyprland's configreloaded event.
			apply(mon.name, { "reload" }, nil)
		end
	end)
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
	if not render() and not busy then
		monitors.refresh()
	end
end

function onScroll(axis, steps, startsGesture)
	-- One step per gesture: each change reconfigures the monitor, so a flick of the
	-- wheel shouldn't skip several scales.
	if axis ~= "vertical" or not startsGesture then
		return
	end
	zoom(steps < 0 and 1 or -1)
end

function onRightClick()
	reset()
end

function onIpc(event)
	if event == "in" then
		zoom(1)
	elseif event == "out" then
		zoom(-1)
	elseif event == "reset" then
		reset()
	end
end
