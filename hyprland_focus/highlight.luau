--!nonstrict
-- The highlight layer. One copy runs per output; the copy on the focused monitor draws
-- a ring around that monitor's bar and a light tint over it; the others draw nothing.
-- service.luau sizes the surface and publishes what to draw.

local highlight = require("./lib/highlight.luau")

local output = layer.outputName()
local shown = nil

local function outputLength(vertical)
	for _, o in noctalia.outputs() do
		if o.name == output then
			return vertical and o.height or o.width
		end
	end
	return nil
end

local function render()
	local style = noctalia.state.get("style")
	local bars = noctalia.state.get("bars")
	local active = output ~= nil
		and type(style) == "table"
		and noctalia.state.get("focused") == output
		and (type(bars) ~= "table" or bars[output] == true)

	local length = active and outputLength(highlight.isVertical(style.bar))
	if not length then
		if shown ~= "" then
			shown = ""
			layer.render(ui.column({}))
		end
		return
	end

	local bar = style.bar
	local vertical = highlight.isVertical(bar)
	local box = highlight.box(bar, style.ring, length)
	local key = noctalia.json.encode({ style, box })
	if key == shown then
		return
	end
	shown = key

	-- Lengthwise: a gap, the ring, a gap. Crosswise: the ring, plus a gap on the
	-- screen-edge side when the bar floats away from the edge.
	local Along = vertical and ui.column or ui.row
	local Across = vertical and ui.row or ui.column
	-- An empty fixed-size box (ui.spacer is flexible and ignores its size).
	local function gap(size, lengthwise)
		if lengthwise == vertical then
			return ui.box({ height = size })
		end
		return ui.box({ width = size })
	end

	local ring = Along({ [vertical and "width" or "height"] = box.depth }, {
		gap(box.ends, true),
		ui.box({
			flexGrow = 1,
			fill = style.tint,
			border = style.color,
			borderWidth = style.ring,
			radius = box.radius,
		}),
		gap(box.ends, true),
	})
	local edgeGap = gap(box.edgeGap, false)
	local atStart = bar.position == "top" or bar.position == "left"
	layer.render(Across({}, atStart and { edgeGap, ring } or { ring, edgeGap }))
end

noctalia.state.watch("focused", render)
noctalia.state.watch("bars", render)
noctalia.state.watch("style", render)
render()
