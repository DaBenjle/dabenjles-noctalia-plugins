# DaBenjle's Noctalia Plugins

An unofficial [Noctalia](https://github.com/noctalia-dev/noctalia) plugin source with my
personal plugins. These are Noctalia v5 plugins (`plugin.toml` + Luau).

## Plugins

| Plugin                            | Description                                                               |
| --------------------------------- | ------------------------------------------------------------------------- |
| [Hyprland Zoom](hyprland_zoom/)   | Scroll to step a Hyprland monitor's scale; each bar zooms its own monitor |
| [Hyprland Focus](hyprland_focus/) | Highlights the bar on the monitor Hyprland has focused                    |

Hyprland Zoom needs Hyprland v0.55 or newer (Lua config).

## Using this source

```sh
noctalia msg plugins source add dabenjle git https://github.com/DaBenjle/dabenjles-noctalia-plugins
noctalia msg plugins enable dabenjle/hyprland_zoom
noctalia msg plugins enable dabenjle/hyprland_focus
```

Then add the `dabenjle/hyprland_zoom:zoom` widget to a bar from Settings, or in
`config.toml`:

```toml
[bar.default]
end = ["dabenjle/hyprland_zoom:zoom"]
```

Hyprland Focus has no widget: enabling it is enough.

### Nix

Pin the repo as a non-flake input and add it as a `path` source. Setting
`plugins.source` replaces Noctalia's default sources, so list those too if you want
them.

```nix
inputs.dabenjles-noctalia-plugins = {
  url = "github:DaBenjle/dabenjles-noctalia-plugins";
  flake = false;
};
```

```nix
programs.noctalia.settings.plugins = {
  enabled = ["dabenjle/hyprland_zoom" "dabenjle/hyprland_focus"];
  source = [
    { name = "official"; kind = "git"; location = "https://github.com/noctalia-dev/official-plugins"; }
    { name = "community"; kind = "git"; location = "https://github.com/noctalia-dev/community-plugins"; }
    { name = "dabenjle"; kind = "path"; location = "${inputs.dabenjles-noctalia-plugins}"; }
  ];
};
```

## Catalog

`catalog.toml` is generated from each `plugin.toml` by
[`.github/workflows/update-catalog.py`](.github/workflows/update-catalog.py) on every
push to `main`.

## License

MIT
