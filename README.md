# egui-rattle

An unofficial, MIT-licensed immediate-mode GUI library for Rattle MPE on Apple silicon. The gallery adapts all 30 demos and 11 diagnostic screens registered by egui 0.38.1. See the [coverage and differences](PARITY.md) for the scope of the port.

Rattle owns layout, controls, input, state and drawing commands. The Objective-C code hosts native AppKit windows, measures and rasterizes text with Core Text, and draws with Metal. The app builds without Cargo, Rust crates or wgpu.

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

For a double-clickable, locally signed app, run `scripts/bundle` and open `.build/Rattle Gallery.app` in Finder. The bundle is for local use and has no Developer ID or notarization.

The build uses `rattle-mac` from `PATH` and links the Objective-C code directly into the executable. Build files and the default compiler cache stay in `.build/`. Set `RATTLE_STORE` to reuse an existing MPE cache.

For a release build, use `RELEASE=1 scripts/build`. This enables `-O3` for Objective-C and removes unused code at link time. Both modes use the baseline Rattle backend in the tested Homebrew MPE package (`2026.12.23.3`).

To save the first frame displayed after layout measurement and exit, use `.build/gallery --snapshot .build/live.png`. The PNG contains only the gallery content at the display’s backing scale. This command opens an AppKit window and requires a Mac desktop session.

## Try the gallery

Start in **Widget Gallery**. Click **Click me!** and watch the checkbox change. Try the radio buttons, selectable labels and combo box together. **Reset** restores this page. For the counter, open **Code Example** and click **Increment**.

Use **Filter** in the **Demos** sidebar to find a page. Click a result to switch pages or Command-click to keep the current page open in another tab. Drag a tab along the tab bar to reorder it or to a pane edge to split the view. With a tab focused, use the arrows to switch tabs, Shift-arrows to reorder and Option-arrows to split. Use **×** to close a page. Collapse **Demos** for more space in narrow windows.

- **Text Edit** shows the current selection. Double-click a word, triple-click a line or extend the selection with Shift. Try Option-arrows with emoji and accented text.
- **Table** can show up to 100,000 rows. Select **Thousands of mixed rows**, adjust **Rows**, resize columns and jump to a row.
- **Painting** shares its drawing with a native preview. Choose **Extra Viewport** and click **Open window**, then draw in **Painting**.
- **Files** accepts Finder drops and opens native file and folder pickers. **Save as…** returns a path without writing a file. **Screenshot** captures the gallery window.
- **Notebook** keeps each note’s text and undo history separate. Closing the notebook preserves notes until you quit. The gallery saves **Light theme** across launches.

See the [full list](PARITY.md) for more examples. Each upstream page links to its original Rust source.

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

The [portable UI](ui/src) assigns sequential IDs to interactive controls. Use `ui.with_id(seed, index, …)` for groups that can move. Choose a distinct pair for each group. Use `set_local_id` for an offset within a group and `set_next_id` for an absolute starting ID. Stable IDs keep focus, selection and pointer capture with the same control when the layout changes.

The Mac runner calls `ui.begin(screen, event, text)` and `ui.end()` around each pass. A custom host must do the same. Use `egui_mac::run_sized` to choose the initial dimensions as in the [gallery](gallery/main.rt).

### Layout and editing

- Arrange controls with `Layout`, `Frame` and `Grid`. Divide a strip into fixed, fractional and weighted tracks. Keep a `Panel` in app state for a resizable edge or use `Dock` to let users rearrange tabs. The [gallery](demo/src/lib.rt) combines both with a separate `ScrollArea` for each page.
- Give each floating `Window` a stable ID in `1..0xffff0000`. Use `Popup` for a menu or context menu, or a modal to block interaction behind it. The [notebook](demo/src/notebook.rt) shows how to use a window, tooltip and menu together.
- Bind `text_edit_singleline` or `text_edit_multiline` to a mutable string. Multiline fields wrap by default. Use `TextEdit::code` for unwrapped monospace text. Selection follows Unicode graphemes and word boundaries. A Mac input method can mark provisional text, then commit it as one undo step.
- Each of the 64 most recently used editors retains up to 100 changes. Changing the string externally clears its history. Call `ui.forget_editor(id)` for one field or `ui.clear_editor_memory()` for a full reset. Use `ui.request_repaint()` for another frame without input.

### Desktop controls and graphics

Use `ui.tabs` with a selected index and `ui.tree_node` with an expanded flag. The `ui.table` callback receives a row and column for each visible cell. The table uses equal columns and fixed-height rows. Keep its scroll offset in app state. For resizable columns and mixed row heights, use [DataTable](demo/src/pages/table.rt). For drag and drop, pass a stable item ID to `ui.drag_source`. A matching `ui.drop_target` returns the ID once on release inside that viewport.

Combine `Span` values with `ui.rich_label`. Each span can change size, color, weight, italics and face. Face 0 uses the system font and 1 uses monospace. Call `egui_mac::load_font(2, bytes)` before drawing to load your own font from memory. Use a different slot for each face. The app never installs fonts into macOS.

Use `Texture::new` for reusable RGBA pixels, then submit the same texture with `ui.canvas.texture`. The renderer caches uploads by size and contents. On Mac, the optional `ui.host.decode` callback loads images from bytes, including SVG at a requested pixel size. The canvas draws paths, Bézier curves, gradients and meshes. Use [Scene](demo/src/pages/scene.rt) for a zoomable view. Set `ui.canvas.theme` before drawing to switch between the built-in dark and light palettes.

### Windows, preferences and accessibility

The runner calls the same closure for every window. Branch on `ui.event().viewport` to separate their contents. The root is 0. Call `ui.open_viewport(1, "Preview")` on a click. Use `ui.repaint_viewport(1)` when shared data changes and `ui.close_viewport(1)` to dismiss the window. Each viewport has its own focus, editor history and pointer state. Closing a child sends the root a `VIEWPORT_CLOSED` event with the child ID in `key`. Closing the root exits the app.

Use `egui_mac::save` and `egui_mac::load` for small, non-secret UTF-8 preferences up to 1 MiB each. Prefix keys with your app name. The runner uses a shared macOS defaults suite.

Use `ui.open_files` or `ui.save_file` with a request ID. Poll `ui.chosen_files(id)` in subsequent passes. An empty response list means the user cancelled. See [Files](demo/src/pages/files.rt) for multiple selection, file types, folders and drag-and-drop.

The Mac bridge exposes common visible controls, labels, values, focus, press and slider actions. It supports text ranges and selection changes, and links visible row controls to their row. Label controls with `ui.accessible_label` and describe custom widgets with `ui.describe`. The accessibility hierarchy remains flat.

## Check without opening a window

| Command | Coverage |
| --- | --- |
| `scripts/build tests && .build/tests` | Rattle layout, input, editing, overlays, widgets, gallery and notebook state |
| `scripts/compare` | Run the suite and compare [31 pointer events](tests/trace.txt), [11 checkbox events](tests/check.txt) and 387 slider intervals with egui 0.38.1. Only this check needs Cargo and Rust 1.95 or later. |
| `scripts/test-metal` | Verify native text composition, image decoding, primitives and 53 gallery states at each of 1× and 2× on a Metal device |
| `scripts/prove` | Verify 11 functions in the [rules library](rules/src/lib.rt) with the MPE prover for Apple silicon |
| `scripts/audit /path/to/egui` | Match the [inventory](PARITY.md) and gallery links to an egui 0.38.1 checkout |

The Metal test writes 106 PNGs to `.build/`. It checks dimensions and color channels and compares the initial screen with **Reset** after focus clears. It includes every page, a compact window, editing, scrolling, drag and drop, painting and the notebook’s marked text and copy menu. These checks supply events directly. Testing a live input method and its candidate window requires a desktop session.

Set `RELEASE=1` to run the build and renderer checks with release settings. The trace uses milliseconds, event kind, x and y. Kinds 0–3 mean paint, move, press and release. It covers overlapping targets, drags, presses outside the widgets and a long hold.

### Proof scope

The native check uses the prover shipped with Homebrew MPE. Set `RATTLE_PROVE` to override its path. It checks release ownership, consuming a click, clamping, bounded steps, scrolling, split widths, window bounds, selection ordering, insertion indices, visible row ranges and panel sizing. The proofs apply only to these rules. They do not verify the renderer, the AppKit integration or the entire UI.

### Optional Linux proofs

The Mac build and tests skip this proof step. To check the rules separately on Linux, put the [Foundation x86-64 Linux preview 4 kit](https://github.com/rattle-foundation/rattle/releases/tag/v0.1.0-preview.4) on `PATH` and use Python 3.11 or later.

```sh
cd rules
cargo-rattle prove
```

## License

See [LICENSE](LICENSE) for this port and [LICENSE-egui](LICENSE-egui) for the upstream MIT notice. Unicode 17.0 text boundary data and conformance cases are distributed under [Unicode-3.0](LICENSE-Unicode). The checked-in data builds offline. To verify it against the original Unicode files, use `scripts/unicode-data --fetch --check`.
