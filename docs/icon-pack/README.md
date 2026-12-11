# Icon Pack Architecture

`icons/windows-modern/` (Dark/base) and `icons/windows-modern-light/` (Light mode overlay, `Inherits=windows-modern,hicolor`) contain only `index.theme` metadata in Git. The bundled icons are maintained under `native-assets/core/icons/` and `native-assets/core/icons-light/`. Their role mapping is [native-assets-map.json](../../core/resources/import/native-assets-map.json); source provenance is recorded in the [asset manifest](../../native-assets/core/manifest.json) and [resource audit](../windows11-26h2-resource-audit.json). Installation uses the bundled resources, not the retired private import tooling.

## Maintenance Guidelines

- Map icons strictly from verified `26H2/` originals (`SegoeIcons.ttf` v1.56, `.mun` 256×256 PNG groups, `SystemApps`, and `WindowsApps`). Never introduce third-party substitute icon packs or hand-drawn SVGs.
- Follow the [Freedesktop Icon Naming Specification](https://specifications.freedesktop.org/icon-naming-spec/latest/) for semantic names and context directories (`status`, `actions`, `apps`, `devices`, `places`, `mimetypes`, `categories`, `emblems`).
- Preserve distinct optical dimensions and state differences from Windows 11 26H2 across battery, network, volume, Bluetooth, and IME indicators without stretching or artificially equalizing bounds.
- Preserve upstream application brand icons via `Inherits=hicolor` — never override third-party app logos with generic glyphs.
- Validate all mapping edits with `python3 scripts/check-native-icon-import.py --check-light native-assets/core core/resources/import/native-assets-map.json` and `python3 scripts/icon-coverage.py`.
