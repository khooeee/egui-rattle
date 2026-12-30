use egui::{Context, Event, Id, PointerButton, RawInput, Rect, Sense, pos2, vec2};

fn main() {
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
        let pos = pos2(x as f32, y as f32);
        let events = match kind {
            0 => vec![],
            1 => vec![Event::PointerMoved(pos)],
            2 | 3 => vec![Event::PointerButton {
                pos,
                button: PointerButton::Primary,
                pressed: kind == 2,
                modifiers: Default::default(),
            }],
            _ => panic!("Bad event"),
        };
        let input = RawInput {
            time: Some(ms as f64 / 1000.0),
            events,
            screen_rect: Some(Rect::from_min_size(pos2(0., 0.), vec2(400., 300.))),
            ..Default::default()
        };
        let mut result = 0;
        ctx.run_ui(input, |ui| {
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
        })
        .drop_without_applying_deltas();
        println!("{ms} {result}");
    }

    // Compare smart aim over symmetric, signed and fractional ranges.
    for scale in [0.001, 1.0, 250.0] {
        for i in -64..=64 {
            let low = (i as f64 - 0.25) * scale;
            let high = (i as f64 + 1.25) * scale;
            let picked = egui::emath::smart_aim::best_in_range_f64(low, high);
            println!("aim {:.8}", picked);
        }
    }
}
