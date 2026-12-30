# egui-rattle

A port of egui 0.38.1 to Rattle MPE for Mac. Run `scripts/check` before you finish. It takes about half a minute and shows no window.

## Map

| Path | Holds |
| --- | --- |
| `rules/src/lib.rt` | Small proven functions. Prove changes with `scripts/prove` |
| `ui/src` | The library. `ui.rt` is the entry, `input.rt` decides clicks, `overlay.rt` stacks popups, `edit.rt` and `document.rt` edit text |
| `mac` | The Mac host. `runner.rt` runs an app, `Window.m` is the view, `Painter.m` draws, `Accessibility.m` and `Control.m` serve VoiceOver |
| `demo/src` | The gallery. `catalog.rt` lists the pages and `pages/` has one file for each |
| `gallery`, `examples` | Main files of apps |
| `tests` | `parity*.rt` pairs with `tests/reference`, `paint.*` draws with Metal, `native` drives the real host |
| `docs` | The guide and the map of egui’s API |

## Rules

- `.rt` files start with Rust syntax, but there are no crates. `include_bytes!` is missing, iterator chains are slow in hot paths, and integer overflow stops the app.
- When behavior is in doubt, follow egui. For text editing, follow the Mac’s own text view.
- List any new part of egui’s API in `docs/API.md`. `scripts/audit` fails otherwise.
- Tests must not show a window or touch the user’s clipboard, files or preferences.
