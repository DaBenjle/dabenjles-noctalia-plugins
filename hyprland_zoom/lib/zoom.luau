--!nonstrict
-- Zoom actions shared by the bar widget and the dropdown panel: look a monitor up in
-- hyprctl, then step, set or reset its scale.
--
-- Each entry gets its own copy of this module (Noctalia caches modules per entry), so
-- `busy` is per entry: one hyprctl round trip at a time, so a fast scroll can't race
-- itself.

local scales = require("./scales.luau")
local monitors = require("./monitors.luau")

local M = {}

local minScale = noctalia.getConfig("min_scale")
local minLogical = noctalia.getConfig("min_logical_size")
local resetScales = noctalia.getConfig("reset_scales") or {}

local busy = false

-- Called with the new { [connector] = k } map after this entry publishes a scale.
M.onPublish = nil

local function fail(message)
	busy = false
	noctalia.notifyError(noctalia.tr("error.title"), noctalia.tr("error.failed", { message = message }))
end

-- Show a scale for a monitor now, before Hyprland reports it: Hyprland applies a
-- monitor rule a moment after `hyprctl keyword` returns, so reading it back right away
-- gives the old scale. The service's next refresh confirms it.
local function publishScale(name, k)
	local map = {}
	for output, value in noctalia.state.get(monitors.KEY) or {} do
		map[output] = value
	end
	map[name] = k
	monitors.publishMap(map)
	if M.onPublish then
		M.onPublish(map)
	end
end

-- Clean scales for a monitor from `hyprctl -j monitors`, as ascending k values.
function M.candidates(mon)
	return scales.candidates(mon.width, mon.height, minScale, minLogical)
end

-- Look a monitor up in `hyprctl -j monitors`, then call fn(monitor). Does nothing
-- while another action is still running.
function M.withMonitor(name, fn)
	if name == nil or busy then
		return
	end
	busy = true
	local started = monitors.fetch(function(list)
		monitors.publish(list)
		for _, mon in list do
			if mon.name == name then
				busy = false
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

-- Run a hyprctl command that changes something (it prints "ok" on success). On
-- success, show `newScale` (a scale string; nil when unknown, as for a reload).
-- `onDone`, when given, runs once the command has finished, whether or not it worked.
local function apply(name, args, newScale, onDone)
	local function done()
		if onDone then
			onDone()
		end
	end
	if busy then
		done()
		return
	end
	busy = true
	local argv = { "hyprctl" }
	for _, arg in args do
		table.insert(argv, arg)
	end
	local started = noctalia.runAsync(argv, function(res)
		local out = noctalia.string.trim(res.stdout or "")
		if res.timedOut or res.exitCode ~= 0 or out ~= "ok" then
			fail(noctalia.string.trim((res.stderr or "") ~= "" and res.stderr or out))
			done()
			return
		end
		busy = false
		local value = newScale and tonumber(newScale)
		if value ~= nil then
			publishScale(name, scales.toK(value))
		end
		done()
	end)
	if not started then
		fail("could not start hyprctl")
		done()
	end
end

-- Set a monitor to scale k (= scale * 120), keeping its mode and position.
function M.setScale(mon, k, onDone)
	if k == scales.toK(mon.scale) then
		if onDone then
			onDone()
		end
		return
	end
	local scale = scales.format(k)
	apply(mon.name, { "keyword", "monitor", scales.rule(mon, scale) }, scale, onDone)
end

-- Step a monitor to the next clean scale up (direction > 0) or down.
function M.step(mon, direction)
	local target = scales.step(M.candidates(mon), scales.toK(mon.scale), direction)
	if target ~= nil then -- nil: already at the end of the range
		M.setScale(mon, target)
	end
end

-- Restore a monitor's configured scale, or reload Hyprland's config when none is set.
function M.reset(mon, onDone)
	local scale = scales.resetScale(resetScales, mon.name, mon.description or "")
	if scale ~= nil then
		apply(mon.name, { "keyword", "monitor", scales.rule(mon, scale) }, scale, onDone)
	else
		-- The service refreshes on Hyprland's configreloaded event.
		apply(mon.name, { "reload" }, nil, onDone)
	end
end

return M
