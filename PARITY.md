# egui 0.38.1 on Rattle MPE

The reference is [egui 0.38.1](https://github.com/emilk/egui/tree/4c9460b644b27168d16fdadf646f4390aab2250f), including its [demo registry](https://github.com/emilk/egui/blob/0.38.1/crates/egui_demo_lib/src/demo/demo_app_windows.rs). The comparison targets the behavior of Mac apps written in Rattle. The public API, styling and GPU backend differ. Counts of screens are not percentages of API compatibility.

## What the port covers

The gallery has interactive adaptations of all 30 registered demos and 11 diagnostics. **About** and the Mac **Files** page sit outside those counts. From the sidebar, use **Filter** to find a page, then follow **egui’s source** to compare it with the original. Command-click to open another tab and drag it to an edge to split the view.

| Area | Behavior in the port | Automated checks |
| --- | --- | --- |
| Input | Focus, capture, repeated clicks, modifier keys, file and gesture events, cursor changes | [Widgets](tests/widgets.rt), [host events](tests/host.rt) and [input traces](scripts/compare) |
| Text | Unicode 17 graphemes and words, wrapped selection, marked input, password masking, completion and undo | [Boundary cases](tests/unicode.rt), [navigation](tests/navigation.rt) and [editing](tests/edit.rt) |
| Layout | Aligned and wrapping rows, frames, measured grids, weighted strips, resizable panels, docking and nested scrolling | [Layout](tests/arrange.rt), [panels](tests/flexible.rt), [docking](tests/docking.rt) and [scrolling](tests/scrolling.rt) |
| Containers | Modal capture, nested menus, tooltip placement, floating and native windows, pan and zoom | [Containers](tests/containers.rt), [overlays](tests/overlays.rt) and [viewports](tests/demos.rt) |
| Widgets | Numeric mapping and rounding, color selection, custom controls, state history and tables with mixed row heights | [Tables](tests/tables.rt), [page interactions](tests/interactions.rt) and [slider comparisons](tests/reference/src/main.rs) |
| Graphics | Curves, gradients, bands, shadows, styled and rotated text, image loading and SVG | [Geometry](tests/graphics.rt), [Metal primitives](tests/paint.rt) and [gallery renders](tests/snapshots.rt) |
| Mac integration | Open and save sheets, Finder drops, clipboard, frame capture, accessible ranges and row relationships | [Event routing](tests/host.rt), [desktop](tests/desktop.rt) and [native checks](tests/paint.m) |

Run `scripts/audit /path/to/egui` against the pinned checkout to check both inventories, page names and source links. The [gallery tests](tests/gallery.rt) visit every page at two window sizes. The [reference comparison](scripts/compare) checks 42 input events and 387 slider intervals. The remaining tests check the Rattle implementation against explicit expectations.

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

The gallery uses dockable tabs and the Mac renderer uses Core Text, system fonts and Metal. Fonts, line breaks, sizes and colors can differ from the Rust demos. The code editor uses a small built-in highlighter. The SVG test uses a local asset. Multi Touch uses AppKit trackpad gestures in place of individual finger coordinates.

The Mac bridge exposes a flat list of visible controls with links between rows and their controls. Custom drawing still needs app-specific accessibility descriptions. Automated events cover the bridge protocol. VoiceOver navigation, file sheets, Finder drops, physical gestures and input-method candidate placement still need hands-on checks. The [proofs](rules/src/lib.rt) cover individual rules for interaction and layout.
