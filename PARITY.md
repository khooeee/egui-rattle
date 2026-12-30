# egui 0.38.1 on Rattle MPE

The reference is [egui 0.38.1](https://github.com/emilk/egui/tree/4c9460b644b27168d16fdadf646f4390aab2250f), including its [demo registry](https://github.com/emilk/egui/blob/0.38.1/crates/egui_demo_lib/src/demo/demo_app_windows.rs). The comparison targets the behavior of Mac apps written in Rattle. The public API, styling and GPU backend differ. Counts of screens are not percentages of API compatibility.

## Starting point

At `76b1ec5`, Widget Gallery, Painting, Drag and Drop and Dancing Strings had direct adaptations. Table and the native window preview were local examples. Related controls existed for several other demos. The library had 10 formally checked rules, 42 upstream input events and 13 offscreen scenes at each scale.

## Feature audit

| Area | Starting behavior | Work to verify |
| --- | --- | --- |
| Input and responses | Pointer capture, focus, keyboard activation, shortcut keys, wheel, time | Repeated clicks, modifiers, text ranges, gesture and file events, cursor selection, focus isolation |
| Text | Core Text metrics, single and multiline fields, UTF-16 composition, per-field history | Graphemes, word motion, selection, wrapping, styled layout, completions, password masking, accessible navigation |
| Layout | Absolute clipped panels, rows, equal grids, two-pane horizontal split, fixed-column table | Weighted strips, wrapping rows, independent edges, resizing, dockable tabs, table controls, scroll targets |
| Containers | Menus, tooltips, popups, in-app windows, native windows | Modal capture and nested dismissal, placement, window policies, transformed scene |
| Widgets | Basic buttons, number controls, editable text, toggles, progress, links | Numeric ranges, color and style controls, custom containers, non-editor undo |
| Graphics | Metal boxes, strokes, text, image cache, polylines | Curves, gradients, bands, transform and zoom, image import, SVG, frame capture |
| Mac integration | App bundle, preference strings, native windows, basic accessibility actions | File sheets, external drops, clipboard, gestures, accessibility ranges and relationships |
| Evidence | Tests, Rust reference traces, native proof checks, offscreen Metal | Exercise behavior on individual pages, check both backing scales, keep portable and Mac checks separate |

## Demo inventory

The middle column describes the starting point. The last column records the interaction that distinguishes this demo from a static illustration. The diagnostic screens below are tracked separately.

| Upstream demo | Starting point | Interaction |
| --- | --- | --- |
| BandDemo | Missing | Animate a rotated ribbon and adjust fill and stroke |
| PaintBezier | Missing | Move control points on quadratic and cubic curves |
| CodeEditor | Missing | Edit highlighted source and change its presentation |
| CodeExample | Related | Edit the live example and inspect the corresponding code |
| CompletionDemo | Missing | Find and insert a completion at the caret |
| DancingStrings | Adapted | Animate three modes and switch colors |
| DragAndDropDemo | Adapted | Move and reorder items |
| ExtraViewport | Related | Open and inspect a secondary native viewport |
| FontBook | Missing | Browse, inspect and copy glyphs |
| FrameDemo | Missing | Adjust padding, corners, stroke and fill |
| Highlighting | Missing | Let one control highlight another |
| InteractiveContainerDemo | Missing | Interact with a container and its children independently |
| MiscDemoWindow | Related | Try grouped custom controls and password input |
| Modals | Missing | Confirm or cancel edits without click-through |
| MultiTouch | Missing | Translate, magnify and rotate with gestures |
| Painting | Adapted | Draw, adjust strokes and clear |
| Panels | Related | Resize and collapse panels around the center |
| PopupsDemo | Related | Open anchored and contextual menus and dismiss them |
| SceneDemo | Missing | Pan, zoom and reset the scene |
| Screenshot | Missing | Capture the application's Metal frame and inspect it |
| Scrolling | Related | Scroll to a target, track a tail and inspect nesting |
| Sliders | Related | Change numeric range, mapping, precision and step |
| StripDemo | Missing | Allocate fixed, fractional and remaining space |
| TableDemo | Related | Scroll, select, sort and resize columns |
| TextEditDemo | Related | Inspect and change selection and edit text |
| TextLayoutDemo | Related | Control how styled lines wrap and align |
| Tooltips | Related | Exercise hover delays, disabled controls and placement |
| UndoRedoDemo | Related | Undo and redo changes to compound app state |
| WidgetGallery | Adapted | Change shared values, visibility, interaction and opacity |
| WindowOptions | Related | Configure movable, collapsible and resizable windows |

## Diagnostic inventory

| Upstream diagnostic | Starting point | Interaction |
| --- | --- | --- |
| ClipboardTest | Related | Inspect cut, copy and paste |
| CursorTest | Missing | Preview native pointer shapes |
| GridTest | Related | Inspect spacing and clipping |
| IdTest | Related | Surface duplicate control identities |
| InputEventHistory | Missing | Record, pause and clear a bounded event log |
| InputTest | Missing | Inspect live pointer and keyboard input |
| LayoutTest | Related | Change arrangement and alignment |
| ManualLayoutTest | Related | Position and size widgets manually |
| SvgTest | Missing | Render and resize a vector asset |
| TessellationTest | Related | Inspect geometric primitives and clipping |
| WindowResizeTest | Related | Compare constrained window dimensions |

The upstream About pane sits outside these two registries. Helpers such as the password field and toggle are counted with the demos that use them. Docking, system file sheets and external drops are additional Mac port goals. They do not increase the upstream demo count.
