-- Run from the plugin directory: luau tests/scales.test.luau
local scales = require("../lib/scales")

local failures = 0
local function eq(name, got, want)
	if got ~= want then
		failures += 1
		print(`FAIL {name}: got {tostring(got)}, want {tostring(want)}`)
	end
end

local function formatted(width, height)
	local out = {}
	for _, k in scales.candidates(width, height, 0.5, 540) do
		table.insert(out, scales.format(k))
	end
	return table.concat(out, " ")
end

eq("4k", formatted(3840, 2160), "0.5 0.6 0.75 0.8 1 1.2 1.25 1.5 1.6 2 2.4 2.5 3 3.2 3.75 4")
eq("2880x1920", formatted(2880, 1920), "0.5 0.6 0.75 0.8 1 1.2 1.25 1.5 1.6 2 2.4 2.5 3 3.2")
eq("1080p", formatted(1920, 1080), "0.5 0.6 0.75 0.8 1 1.2 1.25 1.5 1.6 2")
eq("1440p", formatted(2560, 1440), "0.5 0.8 1 1.25 1.6 2 2.5")

local fourK = scales.candidates(3840, 2160, 0.5, 540)
eq("step up", scales.step(fourK, scales.toK(1.5), 1), 192)
eq("step down", scales.step(fourK, scales.toK(1.5), -1), 150)
eq("top end", scales.step(fourK, 480, 1), nil)
eq("bottom end", scales.step(fourK, 60, -1), nil)
eq("off-list up", scales.step(fourK, scales.toK(1.33), 1), 180) -- 4/3 -> 1.5
eq("off-list down", scales.step(fourK, scales.toK(1.33), -1), 150) -- 4/3 -> 1.25

eq("format 1", scales.format(120), "1")
eq("format 1.25", scales.format(150), "1.25")
eq("format 0.5", scales.format(60), "0.5")

local map = { ["DP-4"] = "1.5", ["desc: Dell Inc. DELL S2725QS 3S5BT84"] = "1.25", ["*"] = "1" }
eq("reset by name", scales.resetScale(map, "DP-4", "whatever"), "1.5")
eq("reset by desc", scales.resetScale(map, "DP-9", "Dell Inc. DELL S2725QS 3S5BT84"), "1.25")
eq("reset fallback", scales.resetScale(map, "HDMI-A-1", "Some TV"), "1")
eq("reset none", scales.resetScale({}, "HDMI-A-1", "Some TV"), nil)

local mon = { name = "DP-4", width = 3840, height = 2160, refreshRate = 120, x = -1920, y = 0, transform = 0 }
eq("rule", scales.rule(mon, "2"), 'hl.monitor({ output = "DP-4", mode = "3840x2160@120.00000", position = "-1920x0", scale = "2" })')
mon.transform = 1
mon.currentFormat = "XRGB2101010"
eq("rule rotated 10-bit", scales.rule(mon, "2"), 'hl.monitor({ output = "DP-4", mode = "3840x2160@120.00000", position = "-1920x0", scale = "2", transform = 1, bitdepth = 10 })')

if failures > 0 then
	error(`{failures} test(s) failed`)
end
print("all scale tests passed")
