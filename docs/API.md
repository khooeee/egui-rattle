# egui’s API in Rattle

This maps every module with public items in egui 0.38.1 to its counterpart here. **—** means the port leaves it out, with the reason beside it. `scripts/audit` fails when a module is missing or a Rattle name no longer exists.

Names differ because Rattle MPE favours plain structs over builders. An option set with `.min_size(…)` in egui is usually a field here, as in `Button { min_size: [80.0, 24.0], ..Button::new("Save") }.show(ui)`.

## egui: state and input

| egui | In Rattle | Notes |
| --- | --- | --- |
| `egui/src/lib.rs` | `lib.rt` | Exports the library |
| `egui/src/context.rs` | `Ui`, `Host`, `ui.request_repaint`, `ui.request_repaint_after`, `ui.send_viewport`, `ui.request_screenshot`, `ui.check_ids` | One `Ui` holds what `Context` splits up. There is no shared handle to lock |
| `egui/src/memory/mod.rs` | `memory.rt`, `ui.focus`, `ui.focused`, `ui.surrender_focus`, `ui.top_window` | The app owns lasting state |
| `egui/src/memory/theme.rs` | `Theme`, `Palette`, `ui.system_theme` | |
| `egui/src/pass_state.rs` | `input.rt` | |
| `egui/src/id.rs`, `egui/src/id_salt.rs` | `ui.with_id`, `ui.set_next_id`, `ui.set_local_id` | IDs are `u32` numbers in order of creation, not hashes |
| `egui/src/sense.rs` | `Response`, `ui.hover_label` | Each control fixes what it senses |
| `egui/src/response.rs` | `Response`, `ui.drag_started`, `ui.drag_delta`, `ui.drag_total`, `ui.drag_stopped`, `ui.hover_cursor`, `ui.tooltip` | |
| `egui/src/hit_test.rs`, `egui/src/interaction.rs`, `egui/src/widget_rect.rs` | `input.rt` | The proven `rules.release` and `rules.dispatch` decide clicks |
| `egui/src/highlight_state.rs` | `ui.highlight`, `Response.highlighted` | |
| `egui/src/input_state/mod.rs` | `Event`, `ui.event`, `ui.key_down`, `ui.letter_down`, `ui.consume` | |
| `egui/src/input_state/wheel_state.rs` | `Event.delta`, `Event.delta_x` | AppKit already smooths trackpad scrolling |
| `egui/src/input_state/touch_state.rs`, `egui/src/data/input/touch.rs`, `egui/src/data/input/safe_area_insets.rs` | — | Macs have no touch screen. Pinch and rotate arrive as `ZOOM` and `ROTATE` events |
| `egui/src/data/input/event.rs`, `egui/src/data/key.rs`, `egui/src/data/input/pointer_button.rs`, `egui/src/data/input/modifiers.rs`, `egui/src/data/input/mouse_wheel_*.rs` | `Event` | Kinds, keys and modifiers are constants in `event.rt` |
| `egui/src/data/input/modifier_names.rs`, `egui/src/data/input/keyboard_shortcut.rs` | `Shortcut`, `Shortcut::text`, `ui.consume`, `ui.menu_shortcut` | Mac symbols only |
| `egui/src/data/input/event_filter.rs` | `TextEdit.tabs`, `focus.rt` | |
| `egui/src/data/input/ime_event.rs` | `TextInput`, `ime.rt` | |
| `egui/src/data/input/dropped_file.rs`, `egui/src/data/input/hovered_file.rs` | `ui.dropped_files`, `ui.hovered_files` | Gives paths. The app reads the files |
| `egui/src/data/input/raw_input.rs` | `ui.begin` | |
| `egui/src/data/input/viewport_info.rs` | `WindowInfo`, `ui.close_requested` | |
| `egui/src/data/output.rs` | `HostCommand`, `Cursor`, `Ui.copied`, `Ui.url` | Custom cursor images and Dock bouncing are left out |
| `egui/src/data/screenshot_callback.rs` | `ui.request_screenshot`, `Ui.screenshot` | The picture arrives as an event |
| `egui/src/accessibility.rs` | `ui.describe`, `ui.accessible_label`, `ui.announce`, `ui.access_group` | |
| `egui/src/drag_and_drop.rs` | `ui.drag_source`, `ui.drag_payload`, `ui.drop_target` | Payloads are IDs |
| `egui/src/animation_manager.rs` | `ui.animate_bool`, `ui.animate_bool_with`, `ui.animate_value` | Follows the Mac’s Reduce Motion setting |
| `egui/src/gui_zoom.rs` | `Ui.zoom`, `Ui.zoom_with_keyboard` | |
| `egui/src/viewport.rs` | `WindowOptions`, `ViewportCommand`, `ui.open_viewport_with`, `ui.repaint_viewport` | Linux, Windows and web options are left out |
| `egui/src/os.rs` | — | Mac only |
| `egui/src/util/undoer.rs` | `Undoer` | |
| `egui/src/util/id_type_map.rs`, `egui/src/util/fixed_cache.rs`, `egui/src/cache/*.rs` | — | Keep data and caches in the app’s own state |
| `egui/src/plugin.rs` | — | Call shared code from the closure instead |
| `egui/src/embedded_view.rs` | — | Mixing native views into the canvas needs its own design |
| `egui/src/introspection.rs`, `egui/src/style/debug_options.rs`, `egui/src/debug_text.rs`, `egui/src/callstack.rs` | `ui.check_ids` | The other built-in inspectors are left out |

## egui: layout and drawing

| egui | In Rattle | Notes |
| --- | --- | --- |
| `egui/src/ui.rs` | `Ui`, `ui.scope`, `ui.arrange`, `ui.horizontal`, `ui.row`, `ui.wrapped`, `ui.centered`, `ui.columns`, `ui.space`, `ui.allocate`, `ui.enabled_if`, `ui.invisible`, `ui.toggle` | |
| `egui/src/ui_builder.rs` | `ui.scope`, `ui.access_group` | |
| `egui/src/ui_stack.rs` | — | Containers pass what children need directly |
| `egui/src/layout.rs` | `Layout`, `Direction`, `ui.arrange` | |
| `egui/src/grid.rs`, `egui/src/style/grid_style.rs` | `Grid`, `ui.grid` | |
| `egui/src/layers.rs` | `overlay.rt` | Windows, popups, dialogs and tooltips stack in that order |
| `egui/src/painter.rs` | `Canvas` | |
| `egui/src/style/mod.rs`, `egui/src/style/spacing.rs`, `egui/src/style/text_style.rs`, `egui/src/style/interaction.rs` | `Style` | One set of sizes for the whole `Ui` |
| `egui/src/style/visuals.rs`, `egui/src/style/widget_visuals.rs`, `egui/src/widget_style/mod.rs` | `Palette`, `Handle` | 14 named colours |
| `egui/src/style/scroll.rs` | `Bars` | One scroll bar design |
| `egui/src/style/table_style.rs` | `TableStyle` | |
| `egui/src/style/number_formatter.rs` | `Drag.write` | Set for each control |
| `egui/src/theme/*.rs`, `egui/src/class/*.rs` | — | Set `Palette` and `Style`, or pass options to a control |
| `egui/src/load.rs`, `egui/src/load/*.rs` | `ui.load_image`, `ui.load_film` | The app supplies the bytes. Nothing is fetched by address |

## egui: containers

| egui | In Rattle | Notes |
| --- | --- | --- |
| `egui/src/containers/aligned.rs` | `ui.arrange`, `ui.centered` | |
| `egui/src/containers/area.rs` | `Window.frame` | A `Window` without a frame |
| `egui/src/containers/close_tag.rs` | `ui.close_popup`, `Window.open` | |
| `egui/src/containers/collapsing_header.rs` | `Collapsing`, `Collapsing::header`, `ui.collapsing`, `ui.tree_node` | |
| `egui/src/containers/combo_box.rs` | `ui.combo_box` | |
| `egui/src/containers/frame.rs` | `Frame`, `Shadow` | |
| `egui/src/containers/menu.rs` | `ui.menu_button`, `ui.menu_item`, `ui.menu_shortcut`, `ui.submenu`, `ui.submenu_from` | |
| `egui/src/containers/modal.rs` | `ui.modal` | |
| `egui/src/containers/panel.rs` | `Panel`, `Side` | |
| `egui/src/containers/popup.rs` | `Popup`, `Popup::context`, `Popup::always`, `CloseOn`, `RectAlign` | |
| `egui/src/containers/resize.rs` | `Window.resizable`, `ui.resizable` | |
| `egui/src/containers/scene.rs` | `Scene` | |
| `egui/src/containers/scroll_area.rs` | `ScrollArea`, `ScrollArea::show_rows`, `Scroll`, `ui.scroll_area` | |
| `egui/src/containers/scroll_physics.rs` | — | AppKit supplies trackpad momentum. Content stops at its edges |
| `egui/src/containers/sides.rs` | `ui.sides` | |
| `egui/src/containers/tooltip.rs` | `ui.tooltip`, `ui.tooltip_ui`, `ui.tooltip_at_pointer`, `ui.tooltip_placed`, `ui.tooltip_disabled` | |
| `egui/src/containers/window.rs` | `Window`, `WindowDrag`, `Window::on_top` | Windows appear without a fade |

## egui: widgets and text

| egui | In Rattle | Notes |
| --- | --- | --- |
| `egui/src/widgets/mod.rs` | `widgets.rt` | A widget is any function that takes `&mut Ui` |
| `egui/src/widgets/button.rs` | `Button`, `ui.button`, `ui.small_button`, `ui.image_button`, `ui.selectable_label`, `ui.selectable_value` | |
| `egui/src/widgets/checkbox.rs` | `ui.checkbox`, `ui.checkbox_mixed` | |
| `egui/src/widgets/radio_button.rs` | `ui.radio`, `ui.radio_value` | |
| `egui/src/widgets/color_picker.rs` | `ui.color_edit`, `ui.color_picker`, `ui.swatch` | |
| `egui/src/widgets/drag_value.rs`, `egui/src/widgets/value_format.rs` | `Drag`, `Number`, `Radix`, `ui.drag_number`, `ui.drag_angle`, `ui.drag_turns` | |
| `egui/src/widgets/hyperlink.rs` | `ui.link`, `Ui.url` | |
| `egui/src/widgets/image.rs` | `Image`, `Fit`, `Placement`, `Film`, `ui.image`, `ui.film` | |
| `egui/src/widgets/label.rs` | `ui.label`, `ui.paragraph`, `ui.truncated`, `ui.hover_label`, `Style.selectable` | |
| `egui/src/widgets/progress_bar.rs` | `ProgressBar`, `ui.progress_bar` | |
| `egui/src/widgets/separator.rs` | `ui.separator` | |
| `egui/src/widgets/slider.rs`, `egui/src/widgets/slider_core.rs` | `Slider`, `Clamping`, `Handle`, `ui.slide_number` | |
| `egui/src/widgets/range_slider.rs` | `Slider::show_range` | |
| `egui/src/widgets/spinner.rs` | `ui.spinner`, `ui.paint_spinner` | |
| `egui/src/widgets/text_edit/builder.rs` | `TextEdit`, `ui.text_edit_singleline`, `ui.text_edit_multiline`, `ui.text_edit` | |
| `egui/src/widgets/text_edit/completion.rs` | `Suggestion`, `ui.text_edit_completed` | |
| `egui/src/widgets/text_edit/output.rs`, `egui/src/widgets/text_edit/state.rs`, `egui/src/widgets/text_edit/text_buffer.rs` | `ui.selection`, `ui.select_text`, `ui.replace_selection`, `ui.forget_editor` | Edits a `String` |
| `egui/src/widget_text.rs` | `Span`, `ui.rich_label`, `ui.inline`, `ui.strong`, `ui.weak`, `ui.code`, `ui.heading` | |
| `egui/src/text_selection/*.rs` | `ui.has_picked_text`, `pick.rt`, `marks.rt`, `motion.rt` | Labels and editors share word and line movement |
| `egui/src/atomics/*.rs` | `Button.image`, `Button.tail` | Buttons take a picture, a title and trailing text. Free-form content goes in a `Layout` |

## egui_extras

| egui_extras | In Rattle | Notes |
| --- | --- | --- |
| `egui_extras/src/datepicker/*.rs` | `Date`, `ui.date_picker` | Week numbers and limited year ranges are left out |
| `egui_extras/src/image.rs` | `ui.load_image` | |
| `egui_extras/src/layout.rs`, `egui_extras/src/sizing.rs`, `egui_extras/src/strip.rs` | `Track`, `Axis`, `ui.strip`, `ui.split` | |
| `egui_extras/src/table.rs` | `DataTable`, `Column`, `Heights`, `DataTable::scroll_to` | |
| `egui_extras/src/syntax_highlighting.rs` | `TextEdit.highlight` | The app supplies the colours. The gallery has a small Rust highlighter |
| `egui_extras/src/loaders.rs`, `egui_extras/src/loaders/background_decode.rs`, `egui_extras/src/loaders/image_loader.rs`, `egui_extras/src/loaders/svg_loader.rs` | `ui.load_image`, `Host.decode` | macOS decodes PNG, JPEG, HEIC, SVG and more |
| `egui_extras/src/loaders/gif_loader.rs`, `egui_extras/src/loaders/webp_loader.rs` | `Film`, `ui.load_film` | |
| `egui_extras/src/loaders/file_loader.rs`, `egui_extras/src/loaders/http_loader.rs` | — | The app reads files and makes requests |
| `egui_extras/src/svg_glyph.rs` | — | Use an `Image` beside the text |

## emath, ecolor and epaint

| Crate | In Rattle | Notes |
| --- | --- | --- |
| `emath/src/align.rs`, `emath/src/rect_align.rs` | `RectAlign`, `RectAlign::place`, `RectAlign::fit` | |
| `emath/src/easing.rs` | `easing.rt` | |
| `emath/src/smart_aim.rs`, `emath/src/numeric.rs` | `number.simplest`, `Number` | Compared with egui by `scripts/compare` |
| `emath/src/rect.rs`, `emath/src/range.rs` | `Rect` | |
| `emath/src/pos2.rs`, `emath/src/vec2.rs`, `emath/src/vec2b.rs`, `emath/src/rot2.rs`, `emath/src/lib.rs` | `curve.rotate` | Points are `[f32; 2]` |
| `emath/src/rect_transform.rs`, `emath/src/ts_transform.rs` | `Scene` | |
| `emath/src/gui_rounding.rs` | `metal.render` | The renderer lines up text and edges with pixels |
| `emath/src/history.rs`, `emath/src/ordered_float.rs` | — | Not needed by the widgets here |
| `ecolor/src/*.rs` | `Rgba`, `Rgba::mix`, `Rgba::fade`, `Rgba::contrast`, `color_edit.to_hsv`, `color_edit.from_hsv` | 8-bit sRGB with straight alpha |
| `epaint/src/shapes/band_shape.rs`, `epaint/src/shapes/path_shape.rs`, `epaint/src/shapes/bezier_shape.rs`, `epaint/src/shapes/ellipse_shape.rs`, `epaint/src/shapes/circle_shape.rs` | `canvas.path`, `canvas.arrow`, `canvas.ring`, `canvas.ellipse`, `curve.bezier` | |
| `epaint/src/shapes/rect_shape.rs`, `epaint/src/rounded_rect.rs`, `epaint/src/corner_radius*.rs`, `epaint/src/margin*.rs`, `epaint/src/shadow.rs` | `canvas.fill`, `canvas.stroke`, `canvas.corners`, `canvas.shadow`, `Frame` | |
| `epaint/src/shapes/text_shape.rs`, `epaint/src/text/text_layout*.rs` | `TextLayout`, `ui.text_block`, `canvas.rotated_text`, `ui.rich_label` | Letter spacing is left out |
| `epaint/src/shapes/shape.rs`, `epaint/src/shape_transform.rs`, `epaint/src/direction.rs` | `Shape`, `canvas.dashed`, `canvas.dotted`, `canvas.gradient` | |
| `epaint/src/shapes/paint_callback.rs` | — | Draw to a `Texture`. Sharing the Metal encoder would expose the renderer |
| `epaint/src/mesh.rs`, `epaint/src/color.rs`, `epaint/src/brush.rs`, `epaint/src/stroke.rs` | `Mesh`, `Vertex`, `Stroke`, `canvas.mesh` | |
| `epaint/src/image.rs`, `epaint/src/texture_handle.rs`, `epaint/src/textures.rs` | `Texture`, `canvas.texture`, `canvas.tinted` | |
| `epaint/src/text/cursor.rs`, `epaint/src/text/index.rs` | `text.graphemes`, `text.words` | Positions are byte offsets at whole characters |
| `epaint/src/text/fonts.rs`, `epaint/src/text/font_*.rs`, `epaint/src/text/face_store.rs`, `epaint/src/text/family.rs`, `epaint/src/text/glyph_*.rs`, `epaint/src/text/galley_cache.rs`, `epaint/src/text/styled_metrics.rs`, `epaint/src/text/mod.rs` | `metal.load_font`, `Host.glyphs` | Core Text finds, shapes and draws fonts. Font variations are left out |
| `epaint/src/tessellator.rs`, `epaint/src/texture_atlas.rs`, `epaint/src/viewport.rs`, `epaint/src/lib.rs` | `metal.render` | Shapes turn into Metal vertices in `Painter.m` |
| `epaint/src/mutex.rs`, `epaint/src/stats.rs`, `epaint/src/util/*.rs` | — | The UI runs on one thread. `scripts/bench` measures it |

## eframe

| eframe | In Rattle | Notes |
| --- | --- | --- |
| `eframe/src/lib.rs`, `eframe/src/epi.rs`, `eframe/src/native/run.rs`, `eframe/src/native/event_loop_context.rs`, `eframe/src/native/*_integration.rs` | `runner.run`, `runner.run_sized`, `runner.run_with` | AppKit runs the event loop |
| `eframe/src/native/file_storage.rs` | `preferences.save`, `preferences.load` | |
| `eframe/src/native/app_icon.rs`, `eframe/src/icon_data.rs` | — | `scripts/bundle` sets the icon |
| `eframe/src/native/macos.rs` | `WindowOptions.full_content` | |
| `eframe/src/stopwatch.rs` | `Ui.time_ms` | |
| `eframe/src/embedded_view.rs`, `eframe/src/web/*.rs` | — | Mac apps only |
