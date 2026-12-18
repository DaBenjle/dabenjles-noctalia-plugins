--!strict
-- Scale math for Hyprland monitors. Pure: no noctalia.* calls, so it runs under a
-- plain Luau interpreter (see tests/scales.test.luau).
--
-- Scales are handled as k, where scale = k / STEP. Wayland fractional scales move in
-- steps of 1/120, so every scale Hyprland can apply exactly is a whole k.

local M = {}

M.STEP = 120

-- Every clean scale for a monitor of `width` x `height` pixels, as ascending k values.
-- Clean means Hyprland takes it as-is: k divides both 120*width and 120*height, so the
-- logical size is a whole number of pixels. Only scales with at most two decimals are
-- kept (k a multiple of 6), so 1.25 is in and 1.3333 is out.
function M.candidates(width: number, height: number, minScale: number, minLogical: number): { number }
	local lo = math.max(6, math.ceil(minScale * M.STEP))
	local hi = math.floor(math.min(width, height) * M.STEP / minLogical)
	local out = {}
	for k = lo, hi do
		if k % 6 == 0 and (width * M.STEP) % k == 0 and (height * M.STEP) % k == 0 then
			table.insert(out, k)
		end
	end
	return out
end

-- The k nearest to a scale as Hyprland or Wayland reports it (hyprctl rounds to 1.33).
function M.toK(scale: number): number
	return math.floor(scale * M.STEP + 0.5)
end

-- The candidate after `current` going up (direction > 0) or down, or nil at the end.
-- `current` need not be a candidate itself.
function M.step(candidates: { number }, current: number, direction: number): number?
	if direction > 0 then
		for _, k in candidates do
			if k > current then
				return k
			end
		end
	else
		for i = #candidates, 1, -1 do
			if candidates[i] < current then
				return candidates[i]
			end
		end
	end
	return nil
end

-- "1.25", "2", "0.5": at most two decimals, no trailing zeros.
function M.format(k: number): string
	local s = string.format("%.2f", k / M.STEP)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function trim(s: string): string
	return (string.match(s, "^%s*(.-)%s*$") :: string)
end

-- The scale to restore for a monitor, from a map keyed by connector ("DP-1"),
-- description prefix ("desc:Dell Inc. DELL U2720Q"), or "*" for anything else.
-- nil when nothing matches.
function M.resetScale(map: { [string]: string }, name: string, description: string): string?
	if map[name] ~= nil then
		return map[name]
	end
	for key, scale in map do
		if string.sub(key, 1, 5) == "desc:" then
			local prefix = trim(string.sub(key, 6))
			if prefix ~= "" and string.sub(description, 1, #prefix) == prefix then
				return scale
			end
		end
	end
	return map["*"]
end

export type Monitor = {
	name: string,
	width: number,
	height: number,
	refreshRate: number,
	x: number,
	y: number,
	transform: number?,
	currentFormat: string?,
}

-- An `hl.monitor` call (run with `hyprctl eval`, Hyprland v0.55+) that keeps the
-- monitor's mode, position, rotation and 10-bit colour, and changes only its scale.
function M.rule(mon: Monitor, scale: string): string
	local fields = {
		string.format("output = %q", mon.name),
		string.format("mode = %q", string.format("%dx%d@%.5f", mon.width, mon.height, mon.refreshRate)),
		string.format("position = %q", string.format("%dx%d", mon.x, mon.y)),
		string.format("scale = %q", scale),
	}
	if mon.transform ~= nil and mon.transform ~= 0 then
		table.insert(fields, `transform = {mon.transform}`)
	end
	if mon.currentFormat ~= nil and string.find(mon.currentFormat, "2101010", 1, true) then
		table.insert(fields, "bitdepth = 10")
	end
	return `hl.monitor(\{ {table.concat(fields, ", ")} })`
end

return M
