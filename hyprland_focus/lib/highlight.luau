--!strict
-- Where the focus highlight goes and what color it is. Pure: no noctalia.* calls, so
-- it runs under a plain Luau interpreter (see tests/highlight.test.luau).
--
-- The highlight is a translucent tint exactly over the bar, drawn on the bar's own
-- layer and stacked above it. The surface takes no input, so clicks reach the bar. It
-- stretches along the bar's whole screen edge; each output's copy lays the tint out
-- inside it, since margin_ends can be a percentage of the output.

local M = {}

-- The bar's geometry, read from [bar.<name>] (see service.luau).
export type Bar = {
	position: string, -- "top" | "bottom" | "left" | "right"
	thickness: number, -- logical px, bar scale applied
	marginEdge: number, -- gap between the screen edge and the bar
	marginEnds: number | string, -- gap at each end of the bar: px, or "5%" of the output
	radius: number, -- corner radius
	layer: string, -- the bar's layer-shell layer
}

local VERTICAL = { left = true, right = true }

function M.isVertical(bar: Bar): boolean
	return VERTICAL[bar.position] == true
end

-- The gap at each end of the bar in px, for an output `length` px long along the bar.
function M.endsPx(marginEnds: number | string, length: number): number
	if type(marginEnds) == "number" then
		return marginEnds
	end
	local percent = string.match(marginEnds, "^%s*([%d%.]+)%s*%%%s*$")
	if percent ~= nil then
		return math.floor(length * (tonumber(percent) :: number) / 100)
	end
	return tonumber(marginEnds) or 0
end

-- A bar touching the screen edge has square corners on that side (rounded or flared
-- ones, with concave_edge_corners, only on the inner side). The tint's edge-side
-- corners are pushed off-screen then, so its sides run straight into the screen edge.
local function touchesEdge(bar: Bar): boolean
	return bar.marginEdge <= 0
end

-- How far the surface reaches past the screen edge (as a negative layer margin).
function M.overshoot(bar: Bar): number
	if touchesEdge(bar) then
		return bar.radius
	end
	return 0
end

-- Layer-shell properties for the highlight surface (noctalia.layer.configure): along
-- the bar's edge across the whole output, deep enough to cover the bar, on the bar's
-- layer. It reserves no space and takes no input.
function M.layerProps(bar: Bar): { [string]: any }
	local depth = M.overshoot(bar) + bar.marginEdge + bar.thickness
	local props: { [string]: any } = {
		layer = bar.layer,
		exclusiveZone = -1,
		keyboard = "none",
		clickThrough = true,
		output = "all",
		margins = { [bar.position] = -M.overshoot(bar) },
	}
	if M.isVertical(bar) then
		props.anchors = { bar.position, "top", "bottom" }
		props.width = depth
		props.height = 0
	else
		props.anchors = { bar.position, "left", "right" }
		props.width = 0
		props.height = depth
	end
	return props
end

export type Box = {
	edgeGap: number, -- empty space between the surface's screen-edge side and the tint
	depth: number, -- the tint's size across the bar
	ends: number, -- empty space at each end of the tint, along the bar
	radius: number,
}

-- The tint's place in the surface (exactly over the bar), for an output `length` px
-- long along the bar.
function M.box(bar: Bar, length: number): Box
	local edgeGap = if touchesEdge(bar) then 0 else bar.marginEdge
	return {
		edgeGap = edgeGap,
		depth = M.overshoot(bar) + bar.marginEdge + bar.thickness - edgeGap,
		ends = math.max(0, M.endsPx(bar.marginEnds, length)),
		radius = bar.radius,
	}
end

-- A color setting (a palette role such as "primary", or "#rrggbb") at opacity
-- `alpha` (0..1), as a ui color.
function M.withAlpha(color: string, alpha: number): string
	local a = math.clamp(alpha, 0, 1)
	local hex = string.match(color, "^#(%x%x%x%x%x%x)")
	if hex ~= nil then
		return string.format("#%s%02x", hex, math.floor(a * 255 + 0.5))
	end
	local role = string.match(color, "^([^/]+)") or color
	return `{role}/{a}`
end

return M
