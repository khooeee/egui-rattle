# Build a Mac app

Start from one of the [examples](../examples). Each is a single file.

| Example | Shows |
| --- | --- |
| [counter](../examples/counter.rt) | A button, a label and the state behind them |
| [todo](../examples/todo.rt) | A list that is saved between launches |
| [notes](../examples/notes.rt) | Opening and saving files, shortcuts and “Save changes?” |
| [plot](../examples/plot.rt) | Custom drawing, dragging and animation |

```sh
scripts/build app examples/todo.rt
.build/apps/todo
```

Your main file can live outside this repository. Its path must be free of spaces and `#`. To make a double-clickable app with your own icon:

```sh
scripts/bundle path/to/main.rt --name "My App" --id com.example.myapp --icon icon.png
```

The app is signed for this Mac only. To share it, set `SIGN` to your Developer ID and notarize the result.

## How it works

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

- **State.** Keep it outside the closure. The runner calls the closure for each input event and again to paint, so change state only after `clicked()`, `changed()` or a similar response.
- **Identity.** Controls get numbers in order. Wrap content that can move or disappear in `ui.with_id(seed, index, …)` so that focus and selection stay with the right control.
- **Redrawing.** Input redraws the window. Call `ui.request_repaint()` for another frame, or `ui.request_repaint_after(ms)` for a clock.

## Layout

- `ui.row`, `ui.wrapped`, `ui.sides`, `ui.columns` and `Grid` arrange controls. `ui.arrange` takes a `Layout` for anything else.
- `ui.strip` divides space into fixed, fractional and weighted tracks. A `Panel` has an edge you can drag. `Dock` lets people rearrange tabs.
- Keep a `ScrollArea` in your state, one for each place that scrolls. Its `show_rows` draws only the rows in view.
- Give each `Window` a number of its own, from 1 up to `0xffff0000`. `Popup`, `ui.menu_button` and `ui.modal` open above windows.

## Text

- `ui.text_edit_singleline` and `ui.text_edit_multiline` edit a `String`. `TextEdit` has the other options, such as a password field, a character limit or colors for code.
- Editing follows a Mac text view, including Option and Command with the arrows, marked text from input methods, and undo.
- A document with 20,000 lines takes about 2 ms per key press. Each editor keeps 100 steps of undo. `ui.forget_editor(id)` clears them.

## Look

- `ui.style` sets sizes and spacing. Start from `Style::NORMAL` or `Style::COMPACT`.
- `ui.canvas.theme` is `Theme::Dark`, `Theme::Light` or `Theme::Custom(palette)`. `ui.system_theme()` follows the Mac.
- `ui.zoom` scales the whole app. Set `ui.zoom_with_keyboard` for Command-plus and Command-minus.

## Pictures and drawing

- `ui.load_image(bytes)` reads PNG, JPEG, HEIC, SVG and other formats macOS knows. `ui.load_film(bytes)` reads animated GIF, PNG and WebP. Keep the result in your state.
- `ui.canvas` draws lines, paths, curves, gradients, meshes and rotated text. `Scene` adds panning and zooming.
- `egui_mac::load_font(2, bytes)` loads a font for `Span` face 2. Nothing is installed on the Mac.

## Windows, files and preferences

- The closure runs for every window. `ui.event().viewport` tells them apart, and the first is 0. Open another with `ui.open_viewport(1, "Preview")`.
- When someone closes a window, `ui.close_requested()` is true for one pass. `ui.keep_open()` stops it, as in [notes](../examples/notes.rt).
- `WindowOptions::saved_as` remembers where a window was.
- `ui.open_files` and `ui.save_file` show the Mac’s dialogs. Read the answer with `ui.chosen_files(id)`. An empty list means it was cancelled.
- `egui_mac::save` and `egui_mac::load` keep small texts, up to 1 MiB each. All apps built with this library share one store, so start each key with your app’s name. Don’t keep secrets there.

## Accessibility

Built-in controls report their name, value and state to VoiceOver, and windows, menus, dialogs, lists and tables appear as groups. You add the rest:

- Name a control without visible text with `ui.accessible_label`.
- Describe one you draw yourself with `ui.describe`.
- Group related controls with `ui.access_group`, and speak a result with `ui.announce`.

## A different host

`egui_mac` is one way to run the library. The library itself draws nothing on screen. Call `ui.begin(screen, event, text)` and `ui.end()` around your code, then draw `ui.canvas.shapes`. The [tests](../tests/main.rt) do this without a window.
