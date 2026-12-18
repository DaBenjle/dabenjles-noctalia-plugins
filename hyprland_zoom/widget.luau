--!nonstrict
-- Hyprland Zoom bar widget. Each instance zooms the monitor its own bar is on
-- (barWidget.outputName()), not the focused one, so every bar controls its monitor.
--
-- Scroll up/down steps through clean scales (see lib/scales.luau); right-click resets.
-- Keybinds can drive it over IPC; `focused` picks the widget on the focused monitor:
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused in
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused out
--   noctalia msg plugin dabenjle/hyprland_zoom:zoom focused reset

local scales = require("./lib/scales.luau")

local glyph = noctalia.getConfig("glyph")
local showAt1x = noctalia.getConfig("show_label_at_1x")
local minScale = noctalia.getConfig("min_scale")
local minLogical = noctalia.getConfig("min_logical_size")
local resetScales = noctalia.getConfig("reset_scales") or {}

-- One hyprctl round trip at a time, so a fast scroll can't race itself.
local busy = false

local function currentScale(name)
	for _, o in noctalia.outputs() do
		if o.name == name then
			return o.scaleFactor
		end
	end
	return nil
end

local function render()
	barWidget.setGlyph(glyph)
	local name = barWidget.outputName()
	local scale = name and currentScale(name)
	if scale == nil then
		barWidget.setText("")
		barWidget.clearTooltip()
		return
	end
	local k = scales.toK(scale)
	local label = scales.format(k) .. "x"
	barWidget.setText((k == scales.STEP and not showAt1x) and "" or label)
	barWidget.setTooltip({
		{ key = name, value = label },
		{ key = noctalia.tr("tooltip.hint"), value = "" },
	})
end

local function fail(message)
	busy = false
	noctalia.notifyError(noctalia.tr("error.title"), message)
end

local function hyprctl(args, onOk)
	local argv = { "hyprctl" }
	for _, arg in args do
		table.insert(argv, arg)
	end
	local started = noctalia.runAsync(argv, function(res)
		if res.timedOut or res.exitCode ~= 0 then
			local out = noctalia.string.trim((res.stderr or "") ~= "" and res.stderr or (res.stdout or ""))
			fail(noctalia.tr("error.failed", { message = out }))
			return
		end
		onOk(res.stdout or "")
	end)
	if not started then
		fail(noctalia.tr("error.failed", { message = "could not start hyprctl" }))
	end
end

-- Look up this widget's monitor in `hyprctl -j monitors`, then call fn(monitor).
local function withMonitor(fn)
	local name = barWidget.outputName()
	if name == nil or busy then
		return
	end
	busy = true
	hyprctl({ "-j", "monitors" }, function(stdout)
		local monitors = noctalia.json.decode(stdout)
		for _, mon in monitors or {} do
			if mon.name == name then
				fn(mon)
				return
			end
		end
		fail(noctalia.tr("error.no_monitor", { output = name }))
	end)
end

-- Run the hyprctl command that changes something; it prints "ok" on success.
local function apply(args)
	hyprctl(args, function(stdout)
		busy = false
		local out = noctalia.string.trim(stdout)
		if out ~= "ok" then
			fail(noctalia.tr("error.failed", { message = out }))
		end
		render()
	end)
end

local function zoom(direction)
	withMonitor(function(mon)
		local candidates = scales.candidates(mon.width, mon.height, minScale, minLogical)
		local target = scales.step(candidates, scales.toK(mon.scale), direction)
		if target == nil then
			busy = false -- already at the end of the range
			return
		end
		apply({ "keyword", "monitor", scales.rule(mon, scales.format(target)) })
	end)
end

local function reset()
	withMonitor(function(mon)
		local scale = scales.resetScale(resetScales, mon.name, mon.description or "")
		if scale ~= nil then
			apply({ "keyword", "monitor", scales.rule(mon, scale) })
		else
			apply({ "reload" }) -- no configured scale: let Hyprland re-apply its config
		end
	end)
end

-- Polls the in-process output list (no subprocess), so scale changes made elsewhere,
-- such as a Hyprland reload, show up within a second.
function update()
	noctalia.setUpdateInterval(1000)
	render()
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
