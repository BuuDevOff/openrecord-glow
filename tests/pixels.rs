//! The colors and the alpha the effect gives, on the software device and on the
//! card.
#![cfg(windows)]

use openrecord_glow::{preset, Card, Picture};

const NO_SHADOW: (&str, &str) = ("shadow_color", "#00000000");
const NO_LINE: (&str, &str) = ("thickness", "0");

fn cards() -> Vec<Card> {
    let mut all = vec![Card::software()];
    all.extend(Card::default_card());
    all
}

/// A disc of one color, its edge smooth, on nothing.
fn disc(color: [u8; 3]) -> Picture {
    Picture::new(96, 96, |x, y| {
        let far = (x as f32 - 47.5).hypot(y as f32 - 47.5);
        let much = (30.5 - far).clamp(0.0, 1.0);
        let [r, g, b] = color;
        [r, g, b, (much * 255.0).round() as u8]
    })
}

fn near(a: [u8; 4], b: [u8; 4], by: u8) -> bool {
    a.iter().zip(b).all(|(a, b)| a.abs_diff(b) <= by)
}

#[test]
fn with_nothing_on_the_source_is_as_it_was() {
    let source = Picture::new(61, 47, |x, y| {
        [
            x as u8 * 4,
            y as u8 * 5,
            90,
            if x % 5 == 0 { 128 } else { 255 },
        ]
    });
    for card in cards() {
        for room in ["0", "17"] {
            let made = card.run(&source, &[NO_LINE, NO_SHADOW, ("room", room)], 0.0, 1);
            let want = source.grown(room.parse().unwrap());
            for (a, b) in made.picture.rgba.chunks(4).zip(want.rgba.chunks(4)) {
                assert!(
                    b[3] == 0 && a[3] == 0 || a.iter().zip(b).all(|(a, b)| a.abs_diff(*b) <= 1)
                );
            }
        }
    }
}

#[test]
fn a_smooth_edge_has_no_dark_fringe() {
    // White on white: any pixel darker than white is a fringe.
    let source = disc([255; 3]);
    for card in cards() {
        for place in ["outside", "inside", "centered"] {
            for glow in ["off", "outer", "both", "neon"] {
                let values = [
                    ("outline", place),
                    ("thickness", "6"),
                    ("glow", glow),
                    ("glow_color", "#ffffffff"),
                    NO_SHADOW,
                ];
                let made = card.run(&source, &values, 0.0, 1).picture;
                for pixel in made.rgba.chunks(4).filter(|p| p[3] > 0) {
                    assert!(
                        pixel[..3].iter().all(|c| *c >= 254),
                        "{place} {glow} {pixel:?}"
                    );
                }
            }
        }
    }
}

#[test]
fn an_outline_joins_the_source_without_a_gap() {
    let source = disc([0, 0, 255]);
    for card in cards() {
        let values = [
            ("thickness", "8"),
            ("color", "#ff0000ff"),
            ("room", "20"),
            NO_SHADOW,
        ];
        let made = card.run(&source, &values, 0.0, 1).picture;
        for y in 0..made.height {
            for x in 0..made.width {
                let far = (x as f32 - 67.5).hypot(y as f32 - 67.5);
                let [r, g, b, a] = made.at(x, y);
                if far < 37.0 {
                    assert_eq!(a, 255, "at {x}, {y}");
                    assert!(g == 0 && r.abs_diff(255 - b) <= 2, "{r} {g} {b}");
                }
                if far > 40.0 {
                    assert_eq!(a, 0, "at {x}, {y}");
                }
            }
        }
    }
}

#[test]
fn a_source_that_fills_its_picture_is_a_rectangle() {
    let source = Picture::new(80, 60, |_, _| [0, 0, 255, 255]);
    for card in cards() {
        // Inside, with no room at all.
        let values = [
            ("outline", "inside"),
            ("thickness", "5"),
            ("room", "0"),
            ("color", "#ff0000ff"),
            NO_SHADOW,
        ];
        let made = card.run(&source, &values, 0.0, 1).picture;
        for y in 0..60 {
            for x in 0..80 {
                let line = x < 5 || y < 5 || x >= 75 || y >= 55;
                let want = if line {
                    [255, 0, 0, 255]
                } else {
                    [0, 0, 255, 255]
                };
                assert!(near(made.at(x, y), want, 2), "{x} {y} {:?}", made.at(x, y));
            }
        }
        let made = card
            .run(
                &source,
                &[
                    ("thickness", "10"),
                    ("room", "20"),
                    ("color", "#ff0000ff"),
                    NO_SHADOW,
                ],
                0.0,
                1,
            )
            .picture;
        assert!(
            near(made.at(60, 10), [255, 0, 0, 255], 2),
            "{:?}",
            made.at(60, 10)
        );
        assert_eq!(made.at(60, 9)[3], 0);
        assert!(near(made.at(60, 20), [0, 0, 255, 255], 2));
    }
}

#[test]
fn a_source_one_can_see_through_is_marked_at_its_edge_only() {
    let source = Picture::new(80, 60, |_, _| [0, 0, 255, 184]);
    for card in cards() {
        for place in ["outside", "inside", "centered"] {
            let values = [
                ("outline", place),
                ("thickness", "4"),
                ("color", "#ff0000ff"),
                ("room", "20"),
                NO_SHADOW,
            ];
            let made = card.run(&source, &values, 0.0, 1).picture;
            for (x, y) in (26..94).flat_map(|x| (26..74).map(move |y| (x, y))) {
                let got = made.at(x, y);
                assert!(near(got, [0, 0, 255, 184], 1), "{place} {x} {y} {got:?}");
            }
        }
    }
}

#[test]
fn a_shadow_is_where_it_falls_and_as_dark_as_asked() {
    let source = Picture::new(80, 60, |_, _| [0, 0, 255, 255]);
    for card in cards() {
        for blur in ["0", "1", "2", "12"] {
            let values = [
                NO_LINE,
                ("shadow_distance", "20"),
                ("shadow_direction", "90"),
                ("shadow_blur", blur),
                ("shadow_color", "#20304080"),
                ("room", "60"),
            ];
            let made = card.run(&source, &values, 0.0, 1).picture;
            // Under the source, 10 pixels before the end of the shadow.
            let [r, g, b, a] = made.at(100, 130);
            assert!(
                near([r, g, b, 0], [0x20, 0x30, 0x40, 0], 2),
                "blur {blur}: {r} {g} {b}"
            );
            assert!(
                a.abs_diff(128) <= if blur == "12" { 8 } else { 2 },
                "blur {blur}: {a}"
            );
            // Half as dark at its end.
            let half = (u32::from(made.at(100, 139)[3]) + u32::from(made.at(100, 140)[3])) / 2;
            assert!(half.abs_diff(64) <= 4, "blur {blur}: {half}");
            assert_eq!(made.at(100, 40)[3], 0);
        }
    }
}

#[test]
fn a_sharp_shadow_has_the_shape_of_the_source_and_its_outline() {
    let source = Picture::new(80, 60, |_, _| [0, 0, 255, 255]);
    for card in cards() {
        let values = [
            ("thickness", "10"),
            ("color", "#ff0000ff"),
            ("shadow_distance", "30"),
            ("shadow_direction", "90"),
            ("shadow_blur", "0"),
            ("shadow_color", "#00ff00ff"),
            ("room", "60"),
        ];
        let made = card.run(&source, &values, 0.0, 1).picture;
        // The outline ends at 130 and its shadow 30 pixels lower.
        assert!(near(made.at(100, 129), [255, 0, 0, 255], 2));
        for y in 130..160 {
            let got = made.at(100, y);
            assert!(near(got, [0, 255, 0, 255], 2), "{y}: {got:?}");
        }
        assert_eq!(made.at(100, 160)[3], 0);
        // And as wide as the outline, no wider.
        assert!(near(made.at(51, 150), [0, 255, 0, 255], 2));
        assert_eq!(made.at(49, 150)[3], 0);
    }
}

#[test]
fn a_blur_is_as_wide_as_asked() {
    // A long straight edge: the shadow falls as the Gaussian integral does. The
    // blur is made at a quarter of the size, so the edge is tried at each of the
    // four places it can have in a block of four pixels.
    let source = Picture::new(400, 200, |_, _| [255; 4]);
    for card in cards() {
        for blur in [2.0_f32, 5.0, 8.0, 20.0, 60.0, 100.0] {
            let mut worst = 0.0_f32;
            for room in [200_u16, 201, 202, 203] {
                if card.is_software() && room > 201 {
                    continue;
                }
                let (text, around) = (blur.to_string(), room.to_string());
                let values = [
                    NO_LINE,
                    ("shadow_distance", "0"),
                    ("shadow_blur", &text),
                    ("shadow_color", "#000000ff"),
                    ("room", &around),
                ];
                let made = card.run(&source, &values, 0.0, 1).picture;
                // How much is left one sigma out: 0.1587.
                let sigma = blur / 2.0;
                let at = f32::from(room) - sigma - 0.5;
                let (low, part) = (at.floor(), at.fract());
                let read = |y: f32| f32::from(made.at(400, y as u32)[3]) / 255.0;
                let got = read(low) * (1.0 - part) + read(low + 1.0) * part;
                worst = worst.max((got - 0.1587).abs());
            }
            println!("blur {blur}: {worst:.4} from 0.1587 at most");
            // The error allowed: a blur narrower than two blocks cannot be exact.
            let allowed = match blur {
                b if b < 8.0 => 0.07,
                b if b < 20.0 => 0.02,
                _ => 0.01,
            };
            assert!(worst < allowed, "blur {blur}: {worst}");
        }
    }
}

#[test]
fn an_inner_glow_stays_inside() {
    let source = disc([0, 0, 0]);
    for card in cards() {
        let values = [
            NO_LINE,
            ("glow", "inner"),
            ("glow_color", "#ff0000ff"),
            NO_SHADOW,
            ("room", "20"),
        ];
        let made = card.run(&source, &values, 0.0, 1).picture;
        let want = source.grown(20);
        for (a, b) in made.rgba.chunks(4).zip(want.rgba.chunks(4)) {
            assert!(a[3].abs_diff(b[3]) <= 1, "alpha {} for {}", a[3], b[3]);
        }
        assert!(made.at(39, 67)[0] > made.at(67, 67)[0]);
    }
}

#[test]
fn it_is_still_unless_it_has_a_speed() {
    let source = disc([90, 90, 90]);
    let card = Card::software();
    for name in [
        "Neon violet",
        "Soft shadow",
        "Sticker",
        "Hard shadow",
        "Glass edge",
        "Two-color halo",
    ] {
        let values = preset(name);
        let values: Vec<_> = values.iter().map(|(k, v)| (&**k, &**v)).collect();
        let [a, b] = [0.0, 7.3].map(|time| card.run(&source, &values, time, 1).picture.rgba);
        assert!(a == b, "{name}");
    }
    for name in ["RGB", "Slow pulse"] {
        let values = preset(name);
        let values: Vec<_> = values.iter().map(|(k, v)| (&**k, &**v)).collect();
        let [a, b] = [0.0, 1.7].map(|time| card.run(&source, &values, time, 1).picture.rgba);
        assert!(a != b, "{name}");
    }
}
