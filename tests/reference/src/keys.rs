use crate::{Dice, frame, pointer_event};
use egui::os::OperatingSystem;
use egui::text_edit::TextEditState;
use egui::util::undoer::{Settings, Undoer};
use egui::{Context, Event, Id, Key, Modifiers, Rect, Sense, TextEdit, pos2, vec2};

pub fn run() {
    history();
    focus();
    drags();
    typing();
}

fn history() {
    let mut dice = Dice(7);
    let mut undoer: Undoer<u32> = Undoer::with_settings(Settings {
        max_undos: 12,
        stable_time: 1.0,
        auto_save_interval: 4.0,
    });
    let mut state = 0;
    let mut time = 0;
    for _ in 0..600 {
        time += 125 * dice.roll(6);
        match dice.roll(10) {
            0..=3 => state = dice.roll(50),
            4 | 5 => state = undoer.undo(&state).copied().unwrap_or(state),
            6 => state = undoer.redo(&state).copied().unwrap_or(state),
            _ => {}
        }
        undoer.feed_state(time as f64 / 1000.0, &state);
        let (undo, redo) = (undoer.has_undo(&state), undoer.has_redo(&state));
        println!("undo {state} {undo} {redo} {}", undoer.is_in_flux());
    }
}

fn press(key: Key, modifiers: Modifiers) -> Vec<Event> {
    vec![Event::Key {
        key,
        physical_key: None,
        pressed: true,
        repeat: false,
        modifiers,
    }]
}

fn focus() {
    let mut dice = Dice(21);
    for _ in 0..12 {
        let mut rects = Vec::new();
        for i in 0..9 {
            let (column, row) = (i % 3, i / 3);
            let x = column as f32 * 130.0 + dice.roll(400) as f32 / 10.0;
            let y = row as f32 * 90.0 + dice.roll(400) as f32 / 10.0;
            let size = vec2(20.0 + dice.roll(60) as f32, 14.0 + dice.roll(30) as f32);
            rects.push(Rect::from_min_size(pos2(x, y), size));
        }
        let ctx = Context::default();
        let mut time = 0;
        for step in 0..40 {
            use Key::*;
            let key = if step == 0 {
                Tab
            } else {
                [Tab, Tab, ArrowLeft, ArrowRight, ArrowUp, ArrowDown][dice.roll(6) as usize]
            };
            let shift = step > 0 && key == Tab && dice.roll(2) == 1;
            let modifiers = if shift {
                Modifiers::SHIFT
            } else {
                Modifiers::NONE
            };
            for events in [press(key, modifiers), vec![]] {
                time += 16;
                frame(&ctx, time, [400., 300.], events, |ui| {
                    for (i, r) in rects.iter().enumerate() {
                        ui.interact(*r, Id::unique(i as u32 + 1), Sense::click());
                    }
                });
            }
            let focused = ctx.memory(|m| m.focused());
            let index = (1..=9u32).find(|i| focused == Some(Id::unique(*i)));
            println!("focus {}", index.unwrap_or(0));
        }
    }
}

fn drags() {
    let mut dice = Dice(33);
    let ctx = Context::default();
    let (mut down, mut time) = (false, 0);
    let (mut x, mut y) = (0, 0);
    for _ in 0..400 {
        time += 16;
        let kind = match dice.roll(4) {
            0 if !down => 2,
            0 => 3,
            _ => 1,
        };
        down = if kind == 1 { down } else { kind == 2 };
        if kind == 1 {
            (x, y) = (dice.roll(12) * 10 + 5, dice.roll(8) * 10 + 5);
        }
        frame(&ctx, time, [400., 300.], pointer_event(kind, x, y), |ui| {
            let rect = Rect::from_min_size(pos2(22., 22.), vec2(56., 36.));
            let r = ui.interact(rect, Id::unique(1u32), Sense::drag());
            let d = r.drag_delta();
            println!("drag {} {} {} {}", d.x, d.y, r.dragged(), r.drag_stopped());
        });
    }
}

fn typing() {
    use Key::*;
    let keys = [
        ArrowLeft, ArrowRight, ArrowLeft, ArrowRight, ArrowUp, ArrowDown, Backspace, Delete, Home,
        End, Enter,
    ];
    let words = ["word", " ", "é", "x, y", "(a+b)", "can't", "snake_case"];
    let command = Modifiers {
        mac_cmd: true,
        command: true,
        ..Default::default()
    };
    let shift = Modifiers::SHIFT;
    for seed in 0..6 {
        let mut dice = Dice(100 + seed);
        let ctx = Context::default();
        ctx.set_os(OperatingSystem::Mac);
        let id = Id::unique("editor");
        let mut text = String::from("Rattle, meet egui!\nA second line\n\nLast words here");
        let mut selected = false;
        for step in 0..150 {
            let events = if step == 0 {
                vec![]
            } else if dice.roll(4) == 0 {
                vec![Event::Text(words[dice.roll(7) as usize].into())]
            } else {
                let key = keys[dice.roll(11) as usize];
                let none = Modifiers::NONE;
                let mut flags =
                    [none, none, shift, command, shift | command][dice.roll(5) as usize];
                if matches!(key, Home | End) {
                    flags = if flags.shift { shift } else { none };
                } else if key == Enter {
                    flags = none;
                } else if matches!(key, ArrowUp | ArrowDown) {
                    flags = if flags.command { command } else { none };
                } else if !matches!(key, ArrowLeft | ArrowRight) {
                    flags = if selected {
                        none
                    } else {
                        Modifiers {
                            shift: false,
                            ..flags
                        }
                    };
                }
                press(key, flags)
            };
            if step == 0 {
                ctx.memory_mut(|m| m.request_focus(id));
            }
            frame(&ctx, 16 * (step + 1), [4000., 1000.], events, |ui| {
                ui.add(
                    TextEdit::multiline(&mut text)
                        .code_editor()
                        .id(id)
                        .desired_width(3900.0),
                );
            });
            let range = TextEditState::load(&ctx, id).and_then(|s| s.cursor.char_range());
            let (anchor, cursor) =
                range.map_or((0, 0), |r| (r.secondary.index.0, r.primary.index.0));
            selected = anchor != cursor;
            if step > 0 {
                println!("type {step} {anchor} {cursor} {}", text.replace('\n', "|"));
            }
        }
    }
}
