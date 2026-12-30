# egui-rattle

An unofficial, MIT-licensed Rattle port of the interactive [egui 0.38.1 Widget Gallery](https://github.com/emilk/egui/blob/0.38.1/crates/egui_demo_lib/src/demo/widget_gallery.rs) for Apple silicon. It implements the subset of egui used by the gallery. The API and styling differ from upstream.

Rattle owns layout, controls, input, state and drawing commands. The Objective-C code hosts one AppKit window, measures and rasterizes text with Core Text, and draws with Metal. The app builds without Cargo, Rust crates or wgpu.

## Run on a Mac

Use an Apple silicon Mac with macOS 15 or later and Xcode Command Line Tools. Install [Rattle MPE](https://github.com/punnerud/rattle-mpe) with Homebrew if `rattle-mac` is missing.

```sh
brew install punnerud/rattle/rattle-mpe
```

From the repository root, build and run the gallery.

```sh
scripts/build
.build/gallery
```

The build uses `rattle-mac` from `PATH` and links the Objective-C code directly into the executable. Build files and the default compiler cache stay in `.build/`. Set `RATTLE_STORE` to reuse an existing MPE cache.

For a release build, use `RELEASE=1 scripts/build`. This enables `-O3` for Objective-C and removes unused code at link time. Both modes use the baseline Rattle backend in the tested Homebrew MPE package (`2026.12.23.3`).

To save the running app’s first Metal frame and exit, use `.build/gallery --snapshot .build/live.png`. The PNG contains only the gallery content at the display’s backing scale. This command opens an AppKit window and requires a Mac desktop session.

## Try the gallery

- Click **Increment** to update the counter. **Reset** restores the whole gallery.
- The button, link, checkbox, image button and toggle share a switch. The radio buttons, selectable labels and combo box share a choice.
- Move the slider or drag the number to change the progress bar. Use Shift with the arrow keys to move the lower range handle.
- Scroll to the color picker and expand the collapsing header to see the spinner. The bottom controls stay visible while you scroll.
- Use Tab or Shift-Tab to move between visible controls. Enter or Space activates a focused button. The text field supports selection, cut, copy and paste. It edits one Unicode scalar at a time and lacks full input method composition.

## Write a control in Rattle

Keep application state between frames. Rebuild the UI for each input event and paint request. A button reports a click once.

```rust
fn counter(ui: &mut egui::Ui, count: &mut u32) {
    ui.horizontal(30.0, |ui| {
        if ui.button("Increment").clicked() {
            *count = count.saturating_add(1);
        }
        ui.label(&format!("Count {}", count));
    });
}
```

The [portable UI](ui/src) assigns interactive controls sequential IDs. Start conditional or reordered groups with a distinct `set_next_id` so focus and pointer capture follow the same control. The [gallery](demo/src) uses row-specific IDs to keep controls stable as rows scroll out of view. The [Mac entry point](gallery/main.rt) connects the UI to [AppKit and Metal](mac).

## Check without opening a window

| Command | Coverage |
| --- | --- |
| `scripts/build tests && .build/tests` | Rattle layout, input, keyboard editing, widgets and gallery state |
| `scripts/compare` | Runs those tests and compares each click in a [31-event trace](tests/trace.txt) with egui 0.38.1. Only this check needs Cargo and Rust 1.95 or later. |
| `scripts/test-metal` | Checks offscreen primitives and seven gallery states at 1× and 2× on a Metal device |

The Metal test saves 14 PNGs under `.build/`. It checks the image dimensions and color channels, then compares the initial screen with the result of Reset after focus clears. The sequence includes text editing, selection, a 480×360 window, scrolling and expanded controls. It supplies events to the Rattle UI directly.

Set `RELEASE=1` to run any of these checks with release settings. The trace uses milliseconds, event kind, x and y. Kinds 0–3 mean paint, move, press and release. It covers overlapping targets, drags, presses outside the widgets and a long hold.

### Optional Linux proofs

The Mac build and tests skip this proof step. To check the rules separately on Linux, put the [Foundation x86-64 Linux preview 4 kit](https://github.com/rattle-foundation/rattle/releases/tag/v0.1.0-preview.4) on `PATH` and use Python 3.11 or later.

```sh
cd rules
cargo-rattle prove
```

The [five contracts](rules/src/lib.rt) cover release ownership, consuming a click, clamping a value, stepping a bounded value and computing a scroll limit. The proof covers that library alone. The Mac application is built without proofs.

## License

See [LICENSE](LICENSE) for this port and [LICENSE-egui](LICENSE-egui) for the upstream MIT notice.
