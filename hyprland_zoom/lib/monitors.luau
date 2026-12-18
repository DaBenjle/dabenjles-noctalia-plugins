--!nonstrict
-- Shared between the widget and the service: read monitors from hyprctl and publish
-- each one's scale to the plugin's shared state.
--
-- Hyprland is the source of truth here. noctalia.outputs() keeps reporting a monitor's
-- old scale after `hyprctl keyword monitor` changes it, so the label can't use it.

local scales = require("./scales.luau")

local M = {}

-- State key holding { [connector] = k } for every monitor, where scale = k / 120.
M.KEY = "scales"

-- Run `hyprctl -j monitors`; call onOk(monitors) with the decoded list, or
-- onError(message). Returns false when hyprctl could not be started.
function M.fetch(onOk, onError)
	return noctalia.runAsync({ "hyprctl", "-j", "monitors" }, function(res)
		if res.timedOut or res.exitCode ~= 0 then
			onError(noctalia.string.trim((res.stderr or "") ~= "" and res.stderr or (res.stdout or "")))
			return
		end
		local monitors, err = noctalia.json.decode(res.stdout or "")
		if type(monitors) ~= "table" then
			onError(err or "could not parse hyprctl output")
			return
		end
		onOk(monitors)
	end)
end

-- Publish the scales in a decoded `hyprctl -j monitors` list.
function M.publish(monitors)
	local map = {}
	for _, mon in monitors do
		if mon.name ~= nil and mon.scale ~= nil then
			map[mon.name] = scales.toK(mon.scale)
		end
	end
	noctalia.state.set(M.KEY, map)
end

-- Fetch and publish, ignoring errors (the next refresh tries again).
function M.refresh()
	return M.fetch(M.publish, function(message)
		noctalia.log(`hyprctl -j monitors failed: {message}`)
	end)
end

return M
