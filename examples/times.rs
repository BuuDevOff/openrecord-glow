//! What the effect costs the graphics card: `cargo run --release --example times`.
#![cfg(windows)]
#![allow(clippy::cast_precision_loss)]

use openrecord_glow::{preset, Card, Picture};

fn main() {
    let card = Card::default_card().expect("a graphics card");
    println!(
        "{}, all passes together, middle and shortest of 60 runs",
        card.name()
    );
    for name in ["seed", "flood", "shape", "blur", "light"] {
        let start = std::time::Instant::now();
        card.effect(&format!("{name}.wgsl"));
        println!("{name}.wgsl read and compiled in {:?}", start.elapsed());
    }
    for (width, height) in [(1920, 1080), (2560, 1440), (3840, 2160)] {
        // Discs all over the picture: many edges.
        let source = Picture::new(width, height, |x, y| {
            let (a, b) = ((x % 480) as f32 - 240.0, (y % 480) as f32 - 240.0);
            let much = (160.5 - a.hypot(b)).clamp(0.0, 1.0);
            [124, 58, 237, (much * 255.0) as u8]
        });
        let time = |name: &str, values: &[(&str, &str)]| {
            let run = card.run(&source, values, 1.0, 60);
            let [took, least] = [run.took, run.least].map(|t| t.as_secs_f64() * 1e3);
            println!("{width} x {height}, {name}: {took:.2} ms, {least:.2} at least");
        };
        for name in ["Sticker", "Soft shadow", "Neon violet", "RGB"] {
            let values = preset(name);
            let values: Vec<_> = values.iter().map(|(k, v)| (&**k, &**v)).collect();
            time(name, &values);
        }
        let most = [
            ("thickness", "100"),
            ("softness", "50"),
            ("glow", "neon"),
            ("glow_size", "100"),
            ("shadow_blur", "100"),
            ("room", "256"),
        ];
        time("everything at its most", &most);
    }
}
