# egui 0.38.1 on Rattle MPE

The reference is [egui 0.38.1](https://github.com/emilk/egui/tree/4c9460b644b27168d16fdadf646f4390aab2250f), including its [demo registry](https://github.com/emilk/egui/blob/0.38.1/crates/egui_demo_lib/src/demo/demo_app_windows.rs). The port aims for the same behavior in Mac apps written in Rattle. Names, styling and the renderer differ. The [API map](docs/API.md) goes through all 251 of egui’s modules and gives the reason for each part left out.

## What the port covers

The gallery has all 30 registered demos and 11 diagnostics. **About**, **Appearance**, **More Widgets** and **Files** are its own. Use **Filter** to find a page, then follow **egui’s source** to compare it with the original.

| Area | Behavior in the port | Automated checks |
| --- | --- | --- |
| Input | Focus, capture, repeated clicks, modifier keys, shortcuts, file and gesture events, cursor changes | [Widgets](tests/widgets.rt), [keyboard](tests/keyboard.rt), [host events](tests/host.rt) and [egui’s own results](tests/parity_keys.rt) |
| Text | Unicode 17 graphemes and words, wrapped selection, marked input, password masking, completion, undo, and selecting text in labels | [Boundary cases](tests/unicode.rt), [navigation](tests/navigation.rt), [editing](tests/edit.rt), [long documents](tests/long_text.rt) and [labels](tests/picking.rt) |
| Layout | Aligned and wrapping rows, frames, measured grids, weighted strips, resizable panels, docking and nested scrolling | [Layout](tests/arrange.rt), [panels](tests/flexible.rt), [docking](tests/docking.rt) and [scrolling](tests/scrolling.rt) |
| Containers | Modal capture, nested menus, tooltip placement, floating and native windows, pan and zoom | [Containers](tests/containers.rt), [overlays](tests/overlays.rt) and [viewports](tests/demos.rt) |
| Widgets | Numeric mapping and rounding, number bases, color selection, collapsing sections, state history and tables with mixed row heights | [Tables](tests/tables.rt), [numbers](tests/numbers.rt), [extras](tests/extras.rt) and [page interactions](tests/interactions.rt) |
| Graphics | Curves, gradients, bands, shadows, styled and rotated text, SVG, pictures and animated pictures | [Geometry](tests/graphics.rt), [Metal primitives](tests/paint.rt), [pixels](tests/pixels.rt) and [gallery renders](tests/snapshots.rt) |
| Look | Dark, light, system and custom themes, sizes, spacing and zoom | [Styles](tests/style.rt) and [gallery renders](tests/snapshots.rt) |
| Mac integration | Window options, open and save sheets, Finder drops, clipboard, screenshots, input methods and grouped accessibility | [The real host](tests/native), [accessibility](tests/access.rt) and [desktop](tests/desktop.rt) |

`scripts/audit path/to/egui` checks both inventories, the page names, the source links and the API map. `scripts/compare` runs egui itself and compares 3,087 results. `scripts/test-native` runs the gallery in the real Mac host with its window hidden and sends random input to every page.

## Demo inventory

| Upstream demo | Gallery page | Try this |
| --- | --- | --- |
| BandDemo | Band | Animate a rotated ribbon and adjust fill and stroke |
| PaintBezier | Bézier Curve | Move control points on quadratic and cubic curves |
| CodeEditor | Code Editor | Edit highlighted source and change its presentation |
| CodeExample | Code Example | Edit the live example and inspect the corresponding code |
| CompletionDemo | Completion | Find and insert a completion at the caret |
| DancingStrings | Dancing Strings | Animate three modes and switch colors |
| DragAndDropDemo | Drag and Drop | Move and reorder items |
| ExtraViewport | Extra Viewport | Open and inspect a secondary native viewport |
| FontBook | Font Book | Browse, inspect and copy glyphs |
| FrameDemo | Frame | Adjust padding, corners, stroke and fill |
| Highlighting | Highlighting | Let one control highlight another |
| InteractiveContainerDemo | Interactive Container | Interact with a container and its children independently |
| MiscDemoWindow | Misc Demos | Try grouped custom controls and password input |
| Modals | Modals | Confirm or cancel edits without click-through |
| MultiTouch | Multi Touch | Translate, magnify and rotate with gestures |
| Painting | Painting | Draw, adjust strokes and clear |
| Panels | Panels | Resize and collapse panels around the center |
| PopupsDemo | Popups | Open anchored and contextual menus and dismiss them |
| SceneDemo | Scene | Pan, zoom and reset the scene |
| Screenshot | Screenshot | Capture the application's Metal frame and inspect it |
| Scrolling | Scrolling | Scroll to a target, track a tail and inspect nesting |
| Sliders | Sliders | Change numeric range, mapping, precision and step |
| StripDemo | Strip | Allocate fixed, fractional and remaining space |
| TableDemo | Table | Scroll, select, sort and resize columns |
| TextEditDemo | Text Edit | Inspect and change selection and edit text |
| TextLayoutDemo | Text Layout | Control how styled lines wrap and align |
| Tooltips | Tooltips | Exercise hover delays, disabled controls and placement |
| UndoRedoDemo | Undo Redo | Undo and redo changes to compound app state |
| WidgetGallery | Widget Gallery | Change shared values, visibility, interaction and opacity |
| WindowOptions | Window Options | Configure movable, collapsible and resizable windows |

## Diagnostic inventory

| Upstream diagnostic | Gallery page | Try this |
| --- | --- | --- |
| ClipboardTest | Clipboard Test | Inspect cut, copy and paste |
| CursorTest | Cursor Test | Preview native pointer shapes |
| GridTest | Grid Test | Inspect spacing and clipping |
| IdTest | ID Test | Surface duplicate control identities |
| InputEventHistory | Input Event History | Record, pause and clear a bounded event log |
| InputTest | Input Test | Inspect live pointer and keyboard input |
| LayoutTest | Layout Test | Change arrangement and alignment |
| ManualLayoutTest | Manual Layout Test | Position and size widgets manually |
| SvgTest | SVG Test | Render and resize a vector asset |
| TessellationTest | Tessellation Test | Inspect geometric primitives and clipping |
| WindowResizeTest | Window Resize Test | Compare constrained window dimensions |

## Differences from egui

**Follows the Mac instead**

- Core Text draws the text with the system fonts, so line breaks and sizes differ.
- Option-arrows and Option-Delete stop where they do in a Mac text view. egui also stops at dots and between separators.
- Option-Up and Option-Down move to the edge of a paragraph. In egui they move by a row.
- Command-Delete with text selected deletes the selection. egui also deletes up to the edge of the line.
- A click has to land on a control. egui also accepts one up to five points away.
- A drag starts after six points of movement, however long the button is held.
- Trackpad momentum comes from macOS. Content stops at its edges without bouncing.

**Different in the gallery**

- Pages open in dockable tabs instead of floating windows.
- Multi Touch uses trackpad gestures. Macs don’t report single fingers to egui either.
- The code editor has a small Rust highlighter, and the SVG test uses a drawing of its own.

**Left out**

- Loading pictures by address, plugins, style classes, embedded native views, Metal callbacks, letter spacing and font variations, window fades, and anything for touch screens, Windows, Linux or the web. The [API map](docs/API.md) has the full list.

**Not checked yet**

- Using the gallery with VoiceOver by ear, a physical trackpad and the candidate window of an input method. The hidden test sends the same events, but nobody has tried them by hand.
- A drawing of your own needs `ui.describe` before VoiceOver can read it.
