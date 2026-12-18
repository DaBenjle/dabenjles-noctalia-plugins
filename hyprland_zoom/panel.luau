--!nonstrict
-- Dropdown opened by clicking the bar widget: lists the monitor's clean scales and
-- applies the one picked. The widget names its monitor in the "menu_output" state
-- just before it opens this panel, since a widget-toggled panel gets no context.

local scales = require("./lib/scales.luau")
local zoom = require("./lib/zoom.luau")

local MENU_OUTPUT = "menu_output"

-- The `hyprctl -j monitors` entry for the monitor the menu is open for; nil while
-- loading.
local mon = nil

local function render()
	if mon == nil then
		panel.render(ui.column({ padding = 8 }, {
			ui.label({ text = noctalia.tr("menu.loading"), color = "on_surface_variant" }),
		}))
		return
	end

	local current = scales.toK(mon.scale)
	local rows = {}
	for _, k in zoom.candidates(mon) do
		local picked = k
		table.insert(rows, ui.button({
			key = `k{k}`,
			text = scales.format(k) .. "x",
			variant = "ghost",
			contentAlign = "start",
			controlSize = "sm",
			selected = k == current,
			onClick = function()
				zoom.setScale(mon, picked, panel.close)
			end,
		}))
	end

	panel.render(ui.column({ padding = 8, gap = 4, flexGrow = 1 }, {
		ui.label({ text = mon.name, fontWeight = "bold", color = "on_surface_variant" }),
		ui.scroll({ flexGrow = 1, gap = 2, revealKey = `k{current}` }, rows),
		ui.separator({}),
		ui.button({
			key = "reset",
			text = noctalia.tr("menu.reset"),
			glyph = "restore",
			variant = "ghost",
			contentAlign = "start",
			controlSize = "sm",
			onClick = function()
				zoom.reset(mon, panel.close)
			end,
		}),
	}))
end

function onOpen()
	mon = nil
	render()
	local name = noctalia.state.get(MENU_OUTPUT) or noctalia.focusedOutputName()
	zoom.withMonitor(name, function(found)
		mon = found
		render()
	end)
end

function onClose()
	mon = nil
end
