# egui-rattle

An unofficial, MIT-licensed immediate-mode GUI library for Rattle MPE on Apple silicon. It ports a subset of egui and includes the [egui 0.38.1 Widget Gallery](https://github.com/emilk/egui/blob/0.38.1/crates/egui_demo_lib/src/demo/widget_gallery.rs), a notebook and a standalone counter. The API and styling differ from upstream.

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
- Use Tab or Shift-Tab to move between visible controls. Enter or Space activates a focused button. The text fields support selection, cut, copy, paste, undo (⌘Z) and redo (⇧⌘Z).
- Open **Notebook** and type in **Inbox**. Switch to **Ideas** and back to keep each note’s text and undo history separate. Drag the divider to widen the list until the four notes form a grid. Move the window by its title bar or resize it from the bottom right.
- Hover over **Help** for a tooltip or click it for shortcuts. The **Copy** menu copies the current note or all nonempty notes. Escape or a click outside dismisses a popup. Closing the notebook keeps the notes in memory. **Reset** or quitting discards them.

## Build your own app

Use the [counter](examples/counter.rt) as a starting point. The app target takes a Rattle entry point and builds it independently of the gallery. MPE manifest paths must be free of spaces and `#`.

```sh
scripts/build app examples/counter.rt
.build/app
```

Keep app state outside the closure. The [runner](mac/runner.rt) calls it once per input event and again to paint. Update state on a response such as `clicked()` or `changed()` to avoid repeating an action on every redraw.

```rust
#![dialect(Rust)]

fn main() -> u8 {
    let mut count: u32 = 0;
    egui_mac::run("Counter", |ui| {
        ui.panel(ui.screen().inset(24.0), |ui| {
            if ui.button("Increment").clicked() {
                count = count.saturating_add(1);
            }
            ui.label(&format!("Count {}", count));
        });
    })
}
```

The [portable UI](ui/src) assigns interactive controls sequential IDs. Start conditional or reordered groups with a distinct `set_next_id` so focus and pointer capture follow the same control. The [gallery](demo/src) uses row-specific IDs to keep controls stable as rows scroll out of view. If you provide your own host, call `ui.begin(screen, event, text)` before each pass and `ui.end()` after it to finalize the drawing and input order. The Mac runner does both automatically.

The [notebook](demo/src/notebook.rt) shows how the controls fit together.

- Nest `panel`, `horizontal`, `columns` and `grid` to clip each region. Grid cells keep their IDs by item index as the column count changes. Give `split` a mutable preferred width, a minimum pane width and the row height. Focus the divider and use the arrow keys or Home and End to move it.
- Keep an `egui::Window` in app state with a unique ID between 1 and `u32::MAX - 2`. These floating windows share one AppKit window. Set `open` to reopen a closed one. Attach a `tooltip` or `popup` to a response. Use `menu_button` for a button that opens a popup and `close_popup` when an action completes.
- Bind `text_edit_singleline` or `text_edit_multiline` to a mutable string. A Mac input method can underline provisional text, then commit it as a single undo step. Escape cancels the preview. Editing moves by Unicode scalar. Multiline fields scroll and use explicit line breaks. Soft wrapping and grapheme-cluster navigation are unsupported.
- The UI tracks up to 100 changes per field for the 64 most recently used editor IDs. Changing the string outside the widget clears its history. Use `ui.clear_editor_memory()` on a full reset to discard every field’s selection and history, including hidden fields. Call `ui.request_repaint()` when another frame is needed without input.

## Check without opening a window

| Command | Coverage |
| --- | --- |
| `scripts/build tests && .build/tests` | Rattle layout, input, editing, overlays, widgets, gallery and notebook state |
| `scripts/compare` | Runs those tests and compares each click in a [31-event trace](tests/trace.txt) with egui 0.38.1. Only this check needs Cargo and Rust 1.95 or later. |
| `scripts/test-metal` | Checks native composition, offscreen primitives and nine gallery states at 1× and 2× on a Metal device |
| `scripts/prove` | Checks eight contracts in the [rules library](rules/src/lib.rt) using the MPE prover for Apple silicon |

The Metal test saves 18 PNGs under `.build/`. It checks the image dimensions and color channels, then compares the initial screen with the result of Reset after focus clears. The sequence includes text editing, selection, a 480×360 window, scrolling, expanded controls, the notebook’s marked text and its copy menu. It supplies events to the Rattle UI directly. Testing a live input method and its candidate window requires a desktop session.

Set `RELEASE=1` to run the build and renderer checks with release settings. The trace uses milliseconds, event kind, x and y. Kinds 0–3 mean paint, move, press and release. It covers overlapping targets, drags, presses outside the widgets and a long hold.

### Proof scope

The native check uses the prover shipped with Homebrew MPE. Set `RATTLE_PROVE` to override its path. It checks release ownership, consuming a click, clamping, bounded steps, scrolling, split widths, window bounds and selection ordering. The proofs apply only to these rules. They do not verify the renderer, the AppKit integration or the entire UI.

### Optional Linux proofs

The Mac build and tests skip this proof step. To check the rules separately on Linux, put the [Foundation x86-64 Linux preview 4 kit](https://github.com/rattle-foundation/rattle/releases/tag/v0.1.0-preview.4) on `PATH` and use Python 3.11 or later.

```sh
cd rules
cargo-rattle prove
```

## License

See [LICENSE](LICENSE) for this port and [LICENSE-egui](LICENSE-egui) for the upstream MIT notice.
