use egui::emath::{RectAlign, easing::Easing, smart_aim::best_in_range_f64};
use egui::{Rect, ecolor, pos2, vec2};

pub fn run() {
    aim();
    easing();
    placement();
    color();
}

fn aim() {
    for scale in [0.001, 1.0, 250.0] {
        for i in -64..=64 {
            let low = (i as f64 - 0.25) * scale;
            let high = (i as f64 + 1.25) * scale;
            println!("aim {:.8}", best_in_range_f64(low, high));
        }
    }
}

fn easing() {
    use Easing::*;
    let curves = [
        [Linear, Linear, Linear],
        [QuadraticIn, QuadraticOut, QuadraticInOut],
        [CubicIn, CubicOut, CubicInOut],
        [SinIn, SinOut, SinInOut],
        [CircularIn, CircularOut, CircularInOut],
        [ExponentialIn, ExponentialOut, ExponentialInOut],
        [BackIn, BackOut, BackInOut],
        [BounceIn, BounceOut, BounceInOut],
    ];
    for (n, curve) in curves.iter().enumerate() {
        for i in 0..=20 {
            let [a, b, c] =
                curve.map(|e| (e.apply(i as f32 / 20.0) * 10000.0 + 0.3).floor() as i32);
            println!("ease {n} {i} {a} {b} {c}");
        }
    }
}

fn placement() {
    let parent = Rect::from_min_size(pos2(100., 80.), vec2(60., 24.));
    for (align, name) in [
        (RectAlign::TOP_START, "TOP_START"),
        (RectAlign::TOP, "TOP"),
        (RectAlign::TOP_END, "TOP_END"),
        (RectAlign::RIGHT_START, "RIGHT_START"),
        (RectAlign::RIGHT, "RIGHT"),
        (RectAlign::RIGHT_END, "RIGHT_END"),
        (RectAlign::BOTTOM_START, "BOTTOM_START"),
        (RectAlign::BOTTOM, "BOTTOM"),
        (RectAlign::BOTTOM_END, "BOTTOM_END"),
        (RectAlign::LEFT_START, "LEFT_START"),
        (RectAlign::LEFT, "LEFT"),
        (RectAlign::LEFT_END, "LEFT_END"),
    ] {
        for (w, h, gap) in [(40., 10., 0.), (90., 70., 4.), (60., 24., 7.5)] {
            let r = align.align_rect(&parent, vec2(w, h), gap);
            println!(
                "place {name} {:.2} {:.2} {:.2} {:.2}",
                r.min.x,
                r.min.y,
                r.width(),
                r.height()
            );
        }
    }
}

fn color() {
    for r in [0u8, 51, 128, 200, 255] {
        for g in [0u8, 77, 128, 255] {
            for b in [0u8, 30, 128, 255] {
                let (h, s, v) = ecolor::hsv_from_rgb([r, g, b].map(|c| c as f32 / 255.0));
                let back = ecolor::rgb_from_hsv((h, s, v)).map(|c| (c * 255.0).round() as u8);
                println!("hsv {h:.4} {s:.4} {v:.4} {back:?}");
            }
        }
    }
}
