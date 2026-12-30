//! Prints what egui does for the inputs in tests/parity.rt.
use egui::{Context, Event, Id, PointerButton, RawInput, Rect, Sense, Ui, pos2, vec2};

mod keys;
mod math;

/// The same generator as in tests/parity.rt.
pub struct Dice(pub u32);

impl Dice {
    pub fn roll(&mut self, sides: u32) -> u32 {
        self.0 = self.0.wrapping_mul(1103515245).wrapping_add(12345);
        (self.0 >> 16) % sides
    }
}

pub fn frame(
    ctx: &Context,
    ms: u32,
    size: [f32; 2],
    events: Vec<Event>,
    body: impl FnMut(&mut Ui),
) {
    let input = RawInput {
        time: Some(ms as f64 / 1000.0),
        events,
        screen_rect: Some(Rect::from_min_size(pos2(0., 0.), size.into())),
        ..Default::default()
    };
    ctx.run_ui(input, body).drop_without_applying_deltas();
}

pub fn pointer_event(kind: u32, x: u32, y: u32) -> Vec<Event> {
    let pos = pos2(x as f32, y as f32);
    match kind {
        0 => vec![],
        1 => vec![Event::PointerMoved(pos)],
        2 | 3 => vec![Event::PointerButton {
            pos,
            button: PointerButton::Primary,
            pressed: kind == 2,
            modifiers: Default::default(),
        }],
        _ => panic!("Bad event"),
    }
}

fn pointer() {
    let mut ctx = Context::default();
    let mut checked = false;
    let mut checkbox = false;
    for line in include_str!("../../trace.txt")
        .lines()
        .chain(["check"])
        .chain(include_str!("../../check.txt").lines())
    {
        if line == "check" {
            ctx = Context::default();
            checkbox = true;
            continue;
        }
        let fields: Vec<u32> = line
            .split_whitespace()
            .map(|v| v.parse().unwrap())
            .collect();
        let [ms, kind, x, y] = fields[..] else {
            panic!("Bad trace row")
        };
        let mut result = 0;
        frame(&ctx, ms, [400., 300.], pointer_event(kind, x, y), |ui| {
            if checkbox {
                let rect = Rect::from_center_size(pos2(30., 30.), vec2(20., 20.));
                let r = ui.put(rect, egui::Checkbox::without_text(&mut checked));
                result = checked as u32 + 2 * r.changed() as u32;
                return;
            }
            for (id, x) in [(1, 10.), (2, 50.)] {
                let rect = Rect::from_min_size(pos2(x, 10.), vec2(80., 30.));
                if ui.interact(rect, Id::unique(id), Sense::click()).clicked() {
                    assert_eq!(result, 0);
                    result = id;
                }
            }
        });
        println!("{ms} {result}");
    }
}

fn main() {
    pointer();
    math::run();
    keys::run();
}
