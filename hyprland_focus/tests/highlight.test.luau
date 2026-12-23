-- Run from the plugin directory: luau tests/highlight.test.luau
local highlight = require("../lib/highlight")

local failures = 0
local function eq(name, got, want)
	if got ~= want then
		failures += 1
		print(`FAIL {name}: got {tostring(got)}, want {tostring(want)}`)
	end
end

eq("ends percent", highlight.endsPx("5%", 2560), 128)
eq("ends percent spaced", highlight.endsPx(" 2.5 % ", 1920), 48)
eq("ends px number", highlight.endsPx(24, 2560), 24)
eq("ends px string", highlight.endsPx("24", 2560), 24)
eq("ends junk", highlight.endsPx("wide", 2560), 0)

-- A top bar flush with the screen edge: the ring's top side and corners go off-screen.
local flush = { position = "top", thickness = 34, marginEdge = 0, marginEnds = "5%", radius = 12, layer = "top" }
local props = highlight.layerProps(flush, 3)
eq("flush layer", props.layer, "top")
eq("flush anchors", table.concat(props.anchors, ","), "top,left,right")
eq("flush height", props.height, 15 + 34 + 3)
eq("flush width", props.width, 0)
eq("flush margin", props.margins.top, -15)
local box = highlight.box(flush, 3, 2560)
eq("flush edgeGap", box.edgeGap, 0)
eq("flush depth", box.depth, props.height)
eq("flush ends", box.ends, 125)
eq("flush radius", box.radius, 15)

-- A floating bottom bar: the ring goes all the way round.
local floating = { position = "bottom", thickness = 30, marginEdge = 8, marginEnds = 10, radius = 0, layer = "bottom" }
props = highlight.layerProps(floating, 3)
eq("floating layer", props.layer, "bottom")
eq("floating height", props.height, 8 + 30 + 3)
eq("floating margin", props.margins.bottom, 0)
box = highlight.box(floating, 3, 1920)
eq("floating edgeGap", box.edgeGap, 5)
eq("floating depth", box.depth, 36)
eq("floating ends", box.ends, 7)
eq("floating radius", box.radius, 0)

-- A vertical bar sizes the surface by width.
local left = { position = "left", thickness = 40, marginEdge = 4, marginEnds = 0, radius = 8, layer = "top" }
props = highlight.layerProps(left, 2)
eq("left anchors", table.concat(props.anchors, ","), "left,top,bottom")
eq("left width", props.width, 4 + 40 + 2)
eq("left height", props.height, 0)
eq("left ends", highlight.box(left, 2, 1080).ends, 0)

eq("alpha role", highlight.withAlpha("primary", 0.3), "primary/0.3")
eq("alpha role with alpha", highlight.withAlpha("primary/0.8", 0.5), "primary/0.5")
eq("alpha hex", highlight.withAlpha("#ff8800", 0.5), "#ff880080")
eq("alpha hex8", highlight.withAlpha("#ff8800cc", 1), "#ff8800ff")
eq("alpha clamp", highlight.withAlpha("primary", 2), "primary/1")

if failures > 0 then
	error(`{failures} test(s) failed`)
end
print("all highlight tests passed")
