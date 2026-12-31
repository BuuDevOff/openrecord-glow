//! The outline against shapes whose edge is known exactly, on the software
//! device and on the card.
#![cfg(windows)]
#![allow(
    clippy::cast_precision_loss,
    clippy::cast_possible_truncation,
    clippy::cast_sign_loss
)]

use openrecord_glow::{Card, Picture};

const NO_SHADOW: (&str, &str) = ("shadow_color", "#00000000");

fn cards() -> Vec<Card> {
    let mut all = vec![Card::software()];
    all.extend(Card::default_card());
    all
}

/// A shape by the distance to its edge, less than 0 inside, blue, each pixel
/// covered as much as the shape covers it.
fn drawn(size: u32, far: impl Fn(f32, f32) -> f32) -> Picture {
    Picture::new(size, size, |x, y| {
        let mut hits = 0;
        for i in 0..256 {
            let (a, b) = ((i % 16) as f32, (i / 16) as f32);
            let at = |p: u32, part: f32| p as f32 + (part + 0.5) / 16.0;
            hits += u32::from(far(at(x, a), at(y, b)) < 0.0);
        }
        [0, 0, 255, ((hits * 255 + 128) / 256) as u8]
    })
}

/// The largest and the mean error of the alpha of an outline outside, over the
/// pixels at its outer edge.
fn errors(card: &Card, source: &Picture, thick: u32, far: Shape) -> (f32, f32) {
    let room = thick + 4;
    let (t, r) = (thick.to_string(), room.to_string());
    let values = [
        ("thickness", &*t),
        ("room", &*r),
        ("color", "#ff0000ff"),
        NO_SHADOW,
    ];
    let made = card.run(source, &values, 0.0, 1).picture;
    let (mut most, mut sum, mut count) = (0.0_f32, 0.0, 0.0);
    for y in 0..made.height {
        for x in 0..made.width {
            let s = far(x as f32 + 0.5 - room as f32, y as f32 + 0.5 - room as f32);
            let want = (thick as f32 + 0.5 - s).clamp(0.0, 1.0);
            let error = (want - f32::from(made.at(x, y)[3]) / 255.0).abs();
            most = most.max(error);
            if want > 0.0 && want < 1.0 {
                sum += error;
                count += 1.0;
            }
        }
    }
    (most, sum / count)
}

type Shape<'a> = &'a dyn Fn(f32, f32) -> f32;

fn circle(cx: f32, cy: f32, r: f32) -> impl Fn(f32, f32) -> f32 {
    move |x, y| (x - cx).hypot(y - cy) - r
}

/// A rectangle turned by `turn`.
fn tilted(c: f32, half: [f32; 2], turn: f32) -> impl Fn(f32, f32) -> f32 {
    move |x, y| {
        let (sin, cos) = turn.sin_cos();
        let (x, y) = (x - c, y - c);
        let a = (x * cos + y * sin).abs() - half[0];
        let b = (y * cos - x * sin).abs() - half[1];
        a.max(0.0).hypot(b.max(0.0)) + a.max(b).min(0.0)
    }
}

#[test]
fn an_outline_is_as_thick_as_asked() {
    let round = circle(80.3, 79.8, 60.4);
    let small = circle(80.3, 79.8, 9.4);
    let slanted = tilted(80.2, [55.0, 30.0], 0.3);
    let straight = tilted(80.0, [55.0, 30.0], 0.0);
    // The largest error allowed at 1 pixel, and from 2 on. A sharp corner that
    // falls inside a pixel is known to less than a pixel only.
    let all: [(&str, Shape, f32, f32); 4] = [
        ("circle", &round, 0.25, 0.2),
        ("dot", &small, 0.25, 0.2),
        ("slanted", &slanted, 0.9, 0.9),
        ("straight", &straight, 0.25, 0.2),
    ];
    let cards = cards();
    for (name, far, thin, most_allowed) in all {
        let source = drawn(160, far);
        for card in &cards {
            // The software device is slow.
            let slow = card.is_software();
            for thick in [1, 2, 3, 5, 10, 25, 50, 100] {
                if slow && ![1, 5, 25].contains(&thick) {
                    continue;
                }
                let (most, mean) = errors(card, &source, thick, far);
                println!("{thick:>3} px, {name}: at most {most:.3}, mean {mean:.3}");
                let allowed = if thick == 1 { thin } else { most_allowed };
                assert!(most <= allowed, "{thick} px, {name}: {most}");
            }
        }
    }
}

/// A picture of 3840 x 2160, on the card only.
#[test]
fn an_outline_is_as_thick_at_the_largest_size() {
    let Some(card) = Card::default_card() else {
        return;
    };
    let far = circle(1920.3, 1080.6, 900.2);
    let source = Picture::new(3840, 2160, |x, y| {
        let much = 0.5 - far(x as f32 + 0.5, y as f32 + 0.5);
        [0, 0, 255, (much.clamp(0.0, 1.0) * 255.0).round() as u8]
    });
    for thick in [1, 2, 5, 25, 100] {
        let (most, mean) = errors(&card, &source, thick, &far);
        println!("{thick:>3} px at 3840 x 2160: at most {most:.3}, mean {mean:.3}");
        assert!(most <= 0.2, "{thick} px: {most}");
    }
}

/// A sharp notch in a full source: the outline is inside, around its point.
#[test]
fn an_outline_goes_around_the_point_of_a_notch() {
    for tip in [80.0, 80.3, 80.5, 80.8] {
        let (sin, cos) = 0.34_f32.sin_cos();
        // Less than 0 in the notch, which opens upwards.
        let far = move |x: f32, y: f32| {
            let (x, y) = ((x - tip).abs(), y - 70.4);
            let along = (x * sin - y * cos).max(0.0);
            let away = (x - along * sin).hypot(y + along * cos);
            away.copysign(x * cos + y * sin)
        };
        let source = drawn(160, |x, y| -far(x, y));
        for card in cards() {
            for thick in [1, 4, 12] {
                let text = thick.to_string();
                let values = [
                    ("outline", "inside"),
                    ("thickness", &*text),
                    ("color", "#ff0000ff"),
                    ("room", "8"),
                    NO_SHADOW,
                ];
                let made = card.run(&source, &values, 0.0, 1).picture;
                // Away from the sides of the picture, which have an outline too.
                for y in 40..130 {
                    for x in 30..130 {
                        if source.at(x, y)[3] < 255 {
                            continue;
                        }
                        // The last pixel and a half of the notch covers less than
                        // half of any pixel: its point is seen higher than it is.
                        let s = thick as f32 + 0.5 - far(x as f32 + 0.5, y as f32 + 0.5);
                        let got = f32::from(made.at(x + 8, y + 8)[0]) / 255.0;
                        let good =
                            (s - 1.8).clamp(0.0, 1.0) - 0.05..=(s + 0.5).clamp(0.0, 1.0) + 0.05;
                        assert!(
                            good.contains(&got),
                            "{thick} px, tip {tip}, {x} {y}: {got} for {s}"
                        );
                    }
                }
            }
        }
    }
}
