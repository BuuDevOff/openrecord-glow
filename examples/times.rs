//! What the effect costs the graphics card: `cargo run --release --example times`.
#![cfg(windows)]
#![allow(clippy::cast_precision_loss)]

use openrecord_glow::{preset, Card, Picture};
use openrecord_gpu::d3d11::compile_effect;
use openrecord_gpu::effect::EffectShader;

fn main() {
    let card = Card::default_card().expect("a graphics card");
    println!(
        "{}, all passes together, middle and shortest of 60 runs",
        card.name()
    );
    // The shortest of three: other programs use the processor too.
    let names =
        ["seed", "flood", "shape", "blur", "line", "light"].map(|name| format!("{name}.wgsl"));
    let given: Vec<String> = std::env::args()
        .filter(|word| word.ends_with(".wgsl"))
        .collect();
    for name in if given.is_empty() {
        names.to_vec()
    } else {
        given.clone()
    } {
        let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join(&name);
        let source = std::fs::read_to_string(path).expect("the shader is there");
        if std::env::var("GLOW_HLSL").is_ok() {
            println!(
                "{}",
                EffectShader::new(&source)
                    .expect("good")
                    .hlsl()
                    .expect("hlsl")
            );
        }
        let mut least = [std::time::Duration::MAX; 2];
        for _ in 0..7 {
            let start = std::time::Instant::now();
            let checked = EffectShader::new(&source).expect("the shader is good");
            let read = start.elapsed();
            compile_effect(&checked).expect("the shader compiles");
            least = [least[0].min(read), least[1].min(start.elapsed() - read)];
        }
        println!(
            "{name} checked in {:.1?}, compiled in {:.0?}",
            least[0], least[1]
        );
    }
    if !given.is_empty() || std::env::args().any(|word| word == "--shaders") {
        return;
    }
    for (width, height) in [(1920, 1080), (2560, 1440), (3840, 2160)] {
        // Discs all over the picture: many edges.
        let source = Picture::new(width, height, |x, y| {
            let (a, b) = ((x % 480) as f32 - 240.0, (y % 480) as f32 - 240.0);
            let much = (160.5 - a.hypot(b)).clamp(0.0, 1.0);
            [124, 58, 237, (much * 255.0) as u8]
        });
        let time = |name: &str, values: &[(&str, &str)]| {
            let run = card.run(&source, values, 1.0, 120);
            let [took, least] = [run.took, run.least].map(|t| t.as_secs_f64() * 1e3);
            println!("{width} x {height}, {name}: {took:.2} ms, {least:.2} at least");
            if height == 2160 {
                let passes = run.passes.iter().map(|t| t.as_secs_f64() * 1e3);
                let passes: Vec<_> = passes.map(|t| format!("{t:.2}")).collect();
                println!("  each pass: {}", passes.join(" "));
            }
        };
        for name in [
            "Neon violet",
            "Soft shadow",
            "Sticker",
            "Hard shadow",
            "RGB",
            "Glass edge",
            "Two-color halo",
            "Slow pulse",
        ] {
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
