# Asset provenance

Theme packs no longer ship third-party wallpaper binaries. `theme-sync`
generates a solid-color `wallpaper.png` from each pack's `background`
palette color (1920×1080 PNG, stdlib Python only).

| Theme | Wallpaper | Provenance |
|---|---|---|
| `fcosta` | generated solid from `colors.css` | Owned — palette-derived |
| Catppuccin Macchiato | generated solid from `colors.css` | Owned — palette-derived |
| Tokyo Night | generated solid from `colors.css` | Owned — palette-derived |

To ship custom artwork instead, place `wallpaper.png` or `wallpaper.jpg` in
the pack and add an empty `.wallpaper-custom` marker file. Record the author,
source URL, license name, and license text here before redistributing that
artwork.

`theme-select` symlinks the present wallpaper to `hypr/current_wallpaper`
(extensionless) for Hyprpaper / Hyprlock / SDDM sync.
