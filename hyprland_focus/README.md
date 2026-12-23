# Hyprland Focus

Highlights the bar on the monitor Hyprland has focused: a colored ring around the bar
and a light tint over it. With a bar on every monitor, you can tell at a glance which
monitor your focus is on.

The highlight follows Hyprland's monitor focus. With the default `follow_mouse`, that
means it moves as soon as the cursor crosses onto another monitor, and also when you
switch monitors from the keyboard.

There is no widget to add: enable the plugin and it works. It finds the bar's size,
position, margins and corner radius in your `[bar.<name>]` settings and draws around
it, on any bar edge.

**Requires Hyprland** and its `hyprctl` on Noctalia's `PATH`.

## Settings

| Setting          | Default   | Meaning                                                  |
| ---------------- | --------- | -------------------------------------------------------- |
| `color`          | `primary` | Ring color: a palette role or `#rrggbb`                  |
| `ring_width`     | `3`       | Ring width in pixels                                     |
| `tint_opacity`   | `0.15`    | How strongly the color tints the focused bar; `0` is off |
| `single_monitor` | `false`   | Also highlight when only one monitor is connected        |
| `bar`            | `default` | Which bar to highlight, as in `[bar.<name>]`             |

```toml
[plugin_settings."dabenjle/hyprland_focus"]
color = "tertiary"
ring_width = 2
tint_opacity = 0.1
```

## How it works

A background service listens to Hyprland's `focusedmon` event and publishes the focused
monitor. The plugin puts a layer surface on every monitor, on the bar's own layer and
stacked above it. The surface takes no clicks, and only the focused monitor's copy
draws anything. The ring sits just outside the bar, so it never covers a widget.

The service also asks `hyprctl -j layers` which monitors show the bar, so a monitor
without one gets no highlight. Every 10 seconds it re-reads the bar settings and the
monitor list, to catch changes made while it runs.

When Noctalia rebuilds a bar (it does after a scale change, for example), the new bar
lands on top of the highlight. The service then hides the highlight and shows it again
a moment later, to put it back on top.

```sh
noctalia msg plugin dabenjle/hyprland_focus:focus all refresh   # re-read everything now
noctalia msg plugin dabenjle/hyprland_focus:focus all restack   # re-stack above the bar
```

## Limitations

- A bar hidden with `noctalia msg bar-hide` or auto-hide still gets a ring: from outside
  Noctalia, a hidden bar looks the same as a shown one.
- A bar that touches the screen edge gets no ring on that side, only along its ends and
  inner edge.
- The ring follows the bar's settings, not its pixels. A bar style that changes the
  bar's shape in other ways may not line up exactly.

## Development

The geometry and color math live in `lib/highlight.luau` and have no Noctalia
dependencies:

```sh
luau tests/highlight.test.luau
noctalia plugins lint .
```
