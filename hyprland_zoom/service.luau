--!nonstrict
-- Keeps the shared per-monitor scales current for every bar's widget, including
-- changes the widgets didn't make (a Hyprland reload, a manual `hyprctl keyword`).
--
-- One hyprctl call serves all widgets. Hyprland events trigger an immediate refresh;
-- a slow poll catches changes that emit no event.

local monitors = require("./lib/monitors.luau")

local POLL_MS = 5000

-- Hyprland socket2 events after which monitor scales may have changed.
local REFRESH_EVENTS = {
	configreloaded = true,
	monitoradded = true,
	monitoraddedv2 = true,
	monitorremoved = true,
	monitorremovedv2 = true,
	reset = true, -- the event stream reconnected; Hyprland replays nothing
}

local inFlight = false

local function refresh()
	if inFlight then
		return
	end
	inFlight = true
	local started = monitors.fetch(function(list)
		inFlight = false
		monitors.publish(list)
	end, function(message)
		inFlight = false
		noctalia.log(`hyprctl -j monitors failed: {message}`)
	end)
	if not started then
		inFlight = false
	end
end

noctalia.compositor.subscribe(nil, function(event)
	if REFRESH_EVENTS[event] then
		refresh()
	end
end)

refresh()

function update()
	noctalia.setUpdateInterval(POLL_MS)
	refresh()
end

function onIpc(event)
	if event == "refresh" then
		refresh()
	end
end
