# Hyprland Zoom

A bar widget that changes a Hyprland monitor's scale. Each widget zooms the monitor its
own bar is on, so with a bar on every monitor, each one has its own zoom control.

- **Click**: open a dropdown of every clean scale for that monitor and pick one.
- **Scroll up / down**: step to the next larger or smaller scale.
- **Right-click**: reset the monitor to its configured scale.
- **Label**: the monitor's current scale, such as `1.5x`. It is hidden at 1x unless
  you turn on *Show label at 1x*.

**Requires Hyprland v0.55 or newer** with a Lua config (`hyprland.lua`). It sets scales
with `hyprctl eval 'hl.monitor(...)'`; older versions (hyprlang, `hyprctl keyword`)
are not supported.

A small background service reads every monitor's scale from `hyprctl` and shares it
with all the widgets. It refreshes right after a widget zooms, on Hyprland monitor and
reload events, and every 5 seconds to catch anything else. (Noctalia's own output list
keeps reporting a monitor's old scale after a runtime change, so it can't be used.)

## Which scales it uses

It only steps through scales Hyprland can apply exactly: multiples of 1/120 that
divide the monitor's resolution into whole logical pixels, with at most two decimals.
So a 4K monitor goes `1 → 1.2 → 1.25 → 1.5 → 1.6 → 2 → ...` and never lands on
`1.3333`. The list is worked out per monitor from its own resolution.

Zooming in stops before the short side drops below *Minimum logical size* (540 by
default). Zooming out stops at *Minimum scale* (0.5 by default).

## Settings

| Setting              | Scope  | Default        | Meaning                                                    |
| -------------------- | ------ | -------------- | ---------------------------------------------------------- |
| `min_scale`          | plugin | `0.5`          | Smallest scale to zoom out to                              |
| `min_logical_size`   | plugin | `540`          | Smallest logical short side to zoom in to                  |
| `reset_scales`       | plugin | `{}`           | Scale to restore on right-click, per monitor (see below)   |
| `glyph`              | widget | `zoom-replace` | Bar glyph                                                  |
| `show_label_at_1x`   | widget | `false`        | Show the label even at 1x                                  |

`reset_scales` keys are a connector name (`DP-1`), a description prefix
(`desc:Dell Inc. DELL U2720Q`, the same form as Hyprland's `desc:` monitor rules), or
`*` for any other monitor. A monitor that matches nothing is reset with
`hyprctl reload`, which re-applies your whole Hyprland config.

```toml
[plugin_settings."dabenjle/hyprland_zoom".reset_scales]
"eDP-1" = "1.5"
"desc:Dell Inc. DELL U2720Q" = "1.25"
"*" = "1"
```

## Keybinds

The widget takes IPC events. `focused` targets the widget on the focused monitor:

```sh
noctalia msg plugin dabenjle/hyprland_zoom:zoom focused in
noctalia msg plugin dabenjle/hyprland_zoom:zoom focused out
noctalia msg plugin dabenjle/hyprland_zoom:zoom focused reset
noctalia msg plugin dabenjle/hyprland_zoom:zoom focused menu    # open the dropdown
noctalia msg plugin dabenjle/hyprland_zoom:scales all refresh   # re-read scales now
```

## Limitations

- Zooming keeps the monitor's position. If your monitor rules use fixed positions
  (`-1920x0`) rather than relative ones (`auto-left`), a zoomed monitor can overlap or
  leave a gap next to its neighbours until you reset it.
- The new rule keeps mode, position, rotation and 10-bit colour. Other per-monitor
  options (VRR, mirroring, colour management) fall back to Hyprland's defaults until
  you reset or reload.
- Needs Hyprland v0.55+ (Lua config) and its `hyprctl` on Noctalia's `PATH`.

## Development

The scale math lives in `lib/scales.luau` and has no Noctalia dependencies:

```sh
luau tests/scales.test.luau
noctalia plugins lint .
```
