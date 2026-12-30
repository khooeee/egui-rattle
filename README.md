# egui-rattle

An unofficial, MIT-licensed port of [egui](https://github.com/emilk/egui) 0.38.1 to Rattle MPE, for apps on Apple silicon Macs.

The interface, layout, input and text editing are written in Rattle. A small Objective-C layer opens the windows, measures text with Core Text and draws with Metal. Apps build without Cargo, Rust crates or wgpu.

- [Build a Mac app](docs/GUIDE.md)
- [What is ported and what differs](PARITY.md)
- [Where each part of egui’s API went](docs/API.md)
- [Changes](CHANGELOG.md)

## Run the gallery

You need macOS 15 or later, the Xcode Command Line Tools and [Rattle MPE](https://github.com/punnerud/rattle-mpe).

```sh
brew install punnerud/rattle/rattle-mpe
scripts/build
.build/gallery
```

For an app you can double-click, run `scripts/bundle` and open `.build/Rattle Gallery.app`.

The gallery has all 30 of egui’s demos, its 11 diagnostic screens and four pages of its own. Type in **Filter** to find one. Command-click opens a page in another tab, and dragging a tab to an edge splits the view. Some places to start:

- **Widget Gallery** has one of everything.
- **Appearance** changes the theme, accent, spacing and text size of the whole gallery. **System**, **Dark** and **Light** are also in the sidebar.
- **Text Edit** shows the selection as you type. Try Option-arrows with emoji.
- **Table** scrolls through 100,000 rows of mixed heights.
- **Painting** and **Extra Viewport** share one drawing between two windows.
- **Files** opens Mac file dialogs and accepts drops from the Finder. It never writes a file.

## Write an app

```sh
scripts/build app examples/todo.rt
.build/apps/todo
```

The [guide](docs/GUIDE.md) explains the rest.

## Check a change

`scripts/check` runs everything below side by side, in about half a minute. None of it shows a window or touches your clipboard, files or preferences.

| Command | What it checks |
| --- | --- |
| `scripts/build tests && .build/tests` | Layout, input, editing and every page, without a Mac window |
| `scripts/compare` | The same, then 3,087 results against egui itself: clicks, drags, focus, typing, undo, easing, colors and placement. Needs Cargo and Rust 1.95 |
| `scripts/test-metal` | Text, pictures and 56 gallery states drawn with Metal at 1× and 2× |
| `scripts/test-native` | The gallery in the real Mac host with its window hidden: pointer, keyboard, input methods, files, windows and accessibility, then random input on all 45 pages |
| `scripts/test-examples` | The example apps, used the same way |
| `scripts/prove` | 14 [rules](rules/src/lib.rt) with the MPE prover |
| `scripts/audit path/to/egui` | That the [inventory](PARITY.md) and [API map](docs/API.md) cover all of egui 0.38.1 |

`scripts/bench` measures speed and memory. `scripts/package` packs a release and builds an app from it. `RELEASE=1` turns on optimization for any build. Everything stays in `.build/`.

### What the proofs cover

The proofs hold for every input to 14 small functions: who receives a click and that it arrives once, clamping and steps, scrolling, split and panel widths, window positions, selection order, moving an item in a list, visible rows, focus order, text limits and moving between rows. They say nothing about the renderer, AppKit or the rest of the library.

`RATTLE_PROVE` picks another prover, and `RATTLE_STORE` another build cache. On Linux, the [Foundation preview 4 kit](https://github.com/rattle-foundation/rattle/releases/tag/v0.1.0-preview.4) can check the same rules with `cd rules && cargo-rattle prove`.

## License

[MIT](LICENSE), with egui’s own [MIT notice](LICENSE-egui). The Unicode 17 text boundary data is under [Unicode-3.0](LICENSE-Unicode), and `scripts/unicode-data --fetch --check` compares it with the original.
