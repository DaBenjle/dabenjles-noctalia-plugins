--!nonstrict
-- Tracks which monitor Hyprland has focused and shows the highlight layer there.
--
-- Publishes to the plugin's shared state, for highlight.luau's per-output copies:
--   focused  connector of the focused monitor, or "" to highlight nothing
--   bars     { [connector] = true } for every monitor showing this bar right now
--   style    the bar's geometry and the highlight's look
--
-- Hyprland's focusedmon event moves the highlight at once (it fires when the cursor or
-- keyboard focus crosses to another monitor). Monitor, reload and bar-surface events
-- trigger a re-read from hyprctl; a slow poll catches anything else, including bar
-- settings changed at runtime.
--
-- The highlight shares the bar's layer and must stay stacked above it, and a surface
-- mapped later lands on top. So when Noctalia rebuilds a bar (it does on a scale
-- change), the highlight is hidden and shown again a moment later, which maps it anew.

local highlight = require("./lib/highlight.luau")

local LAYER = "highlight"
local POLL_MS = 10000
local RESTACK_MS = 300

local barName = noctalia.getConfig("bar") or "default"
local ringWidth = noctalia.getConfig("ring_width") or 3
local color = noctalia.getConfig("color") or "primary"
local tintOpacity = noctalia.getConfig("tint_opacity") or 0.15
local singleMonitor = noctalia.getConfig("single_monitor") == true

local BAR_NAMESPACE = `noctalia-bar-{barName}`

-- Events after which the monitor list (and so the focus) may have changed.
local MONITOR_EVENTS = {
	configreloaded = true,
	monitoradded = true,
	monitoraddedv2 = true,
	monitorremoved = true,
	monitorremovedv2 = true,
	reset = true, -- the event stream reconnected; Hyprland replays nothing
}

local monitorCount = 0
local focused = nil -- connector Hyprland reports as focused
local lastStyle = nil

local function set(key, value)
	if noctalia.json.encode(noctalia.state.get(key)) ~= noctalia.json.encode(value) then
		noctalia.state.set(key, value)
	end
end

local function publishFocus()
	local show = focused ~= nil and (singleMonitor or monitorCount > 1)
	set("focused", show and focused or "")
end

local function hyprctl(args, onOk)
	local argv = { "hyprctl", "-j" }
	for _, arg in args do
		table.insert(argv, arg)
	end
	noctalia.runAsync(argv, function(res)
		if res.timedOut or res.exitCode ~= 0 then
			noctalia.log(`hyprctl {table.concat(args, " ")} failed: {noctalia.string.trim(res.stderr or "")}`)
			return
		end
		local data = noctalia.json.decode(res.stdout or "")
		if type(data) == "table" then
			onOk(data)
		end
	end)
end

local function refreshMonitors()
	hyprctl({ "monitors" }, function(list)
		monitorCount = 0
		for _, mon in list do
			monitorCount += 1
			if mon.focused then
				focused = mon.name
			end
		end
		publishFocus()
	end)
end

-- Which monitors show the bar now (a monitor can have no bar, or a hidden one).
local function refreshBars()
	hyprctl({ "layers" }, function(byMonitor)
		local bars = {}
		for name, mon in byMonitor do
			for _, surfaces in (type(mon) == "table" and mon.levels) or {} do
				for _, surface in surfaces do
					if surface.namespace == BAR_NAMESPACE then
						bars[name] = true
					end
				end
			end
		end
		set("bars", bars)
	end)
end

local function readBar()
	local function get(key, default)
		local value = noctalia.getSetting(`bar.{barName}.{key}`)
		if value == nil then
			return default
		end
		return value
	end
	return {
		position = get("position", "top"),
		thickness = get("thickness", 34) * get("scale", 1),
		marginEdge = get("margin_edge", 0),
		marginEnds = get("margin_ends", 0),
		radius = get("radius", 0) * (noctalia.getSetting("shell.corner_radius_scale") or 1),
		layer = get("layer", "top"),
	}
end

-- Re-read the bar's settings; resize the layer and re-render if they changed.
local function applyStyle()
	local style = {
		bar = readBar(),
		ring = ringWidth,
		color = color,
		tint = highlight.withAlpha(color, tintOpacity),
	}
	local key = noctalia.json.encode(style)
	if key == lastStyle then
		return
	end
	lastStyle = key
	noctalia.layer.configure(LAYER, highlight.layerProps(style.bar, ringWidth))
	noctalia.state.set("style", style)
end

local function refresh()
	applyStyle()
	refreshMonitors()
	refreshBars()
end

-- Hide the highlight now and show it on the next update() tick, mapping it above a
-- bar that was just rebuilt. A burst of bar events (one per monitor) shows it once.
local restackPending = false
local function restack()
	noctalia.layer.hide(LAYER)
	restackPending = true
	noctalia.setUpdateInterval(RESTACK_MS)
end

noctalia.compositor.subscribe(nil, function(event, data)
	if event == "focusedmon" then
		-- data: "MONITOR,WORKSPACE"
		local name = string.match(tostring(data or ""), "^([^,]+)")
		if name ~= nil then
			focused = name
			publishFocus()
		end
	elseif event == "openlayer" or event == "closelayer" then
		if data == BAR_NAMESPACE then
			refreshBars()
			if event == "openlayer" then
				restack()
			end
		end
	elseif MONITOR_EVENTS[event] then
		refreshMonitors()
		refreshBars()
	end
end)

refresh()
noctalia.layer.show(LAYER)

function update()
	noctalia.setUpdateInterval(POLL_MS)
	if restackPending then
		restackPending = false
		noctalia.layer.show(LAYER)
		return
	end
	refresh()
end

function onOutputsChanged()
	refresh()
end

function onIpc(event)
	if event == "refresh" then
		refresh()
	elseif event == "restack" then
		restack()
	end
end
