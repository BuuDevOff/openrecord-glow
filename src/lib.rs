//! Runs the effect of this repository on the graphics card, without
//! OpenRecord, for its tests and its pictures.
//!
//! The engine of OpenRecord compiles the shaders and draws. The order of the
//! passes and the room around the source are given here, as OpenRecord gives them.
#![cfg(windows)]

use std::collections::HashMap;
use std::path::Path;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use openrecord_gpu::d3d11::{
    compile_effect, filter_output_bind_flags, read_texture, upload_image, AdapterPreference,
    D3d11Device, Effect, EffectInputs, EffectParams, GpuTimer, SourceFilterEngine, TexturePool,
    TexturePoolConfig,
};
use openrecord_gpu::effect::EffectShader;
use openrecord_media_core::PixelFormat;
use serde_json::Value;

/// Straight color, four bytes a pixel: red, green, blue, alpha.
#[derive(Clone)]
pub struct Picture {
    pub width: u32,
    pub height: u32,
    pub rgba: Vec<u8>,
}

impl Picture {
    /// The picture `color` gives for each pixel.
    pub fn new(width: u32, height: u32, color: impl Fn(u32, u32) -> [u8; 4]) -> Self {
        let rgba = (0..height)
            .flat_map(|y| (0..width).map(move |x| (x, y)))
            .flat_map(|(x, y)| color(x, y))
            .collect();
        Self {
            width,
            height,
            rgba,
        }
    }

    pub fn at(&self, x: u32, y: u32) -> [u8; 4] {
        let i = ((y * self.width + x) * 4) as usize;
        [0, 1, 2, 3].map(|part| self.rgba[i + part])
    }

    /// With `room` transparent pixels on each side.
    pub fn grown(&self, room: u32) -> Self {
        Self::new(self.width + 2 * room, self.height + 2 * room, |x, y| {
            let inside = x >= room && y >= room && x < room + self.width && y < room + self.height;
            if inside {
                self.at(x - room, y - room)
            } else {
                [0; 4]
            }
        })
    }

    pub fn save(&self, path: &Path) {
        image::save_buffer(
            path,
            &self.rgba,
            self.width,
            self.height,
            image::ColorType::Rgba8,
        )
        .expect("the picture is written");
    }

    fn bgra(&self) -> Vec<u8> {
        self.rgba
            .as_chunks::<4>()
            .0
            .iter()
            .flat_map(|p| [p[2], p[1], p[0], p[3]])
            .collect()
    }
}

fn file(name: &str) -> String {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(name);
    std::fs::read_to_string(path).unwrap_or_else(|error| panic!("{name}: {error}"))
}

/// `effect.json`.
pub fn description() -> Value {
    serde_json::from_str(&file("effect.json")).expect("effect.json is JSON")
}

/// What the shaders are given for `values`; the others have their first value.
pub fn params(values: &[(&str, &str)]) -> [[f32; 4]; 16] {
    let mut params = [[0.0; 4]; 16];
    let description = description();
    let settings = description["settings"].as_array().expect("settings");
    for (key, _) in values {
        assert!(
            settings.iter().any(|s| s["key"] == *key),
            "no setting {key}"
        );
    }
    for (slot, setting) in params.iter_mut().zip(settings) {
        let control = &setting["control"];
        let given = values.iter().find(|(key, _)| setting["key"] == *key);
        let text = given.map_or_else(
            || match &control["default"] {
                Value::String(text) => text.clone(),
                other => other.to_string(),
            },
            |(_, value)| (*value).to_owned(),
        );
        match control["type"].as_str() {
            Some("number") => slot[0] = text.parse().expect("a number"),
            Some("color") => {
                for (at, part) in slot.iter_mut().enumerate() {
                    let byte = u8::from_str_radix(&text[1 + 2 * at..3 + 2 * at], 16);
                    *part = f32::from(byte.expect("a color")) / 255.0;
                }
            }
            Some("choice") => {
                let options = control["options"].as_array().expect("options");
                let place = options.iter().position(|o| o["value"] == text.as_str());
                slot[0] = place.expect("an option") as f32;
            }
            _ => panic!("a control this effect does not use"),
        }
    }
    params
}

/// The values of the preset whose English name is `name`.
pub fn preset(name: &str) -> Vec<(String, String)> {
    let description = description();
    let presets = description["presets"].as_array().expect("presets");
    let found = presets.iter().find(|p| p["label"]["en"] == name);
    let values = found.unwrap_or_else(|| panic!("no preset {name}"))["values"].as_object();
    let values = values.expect("values").iter();
    values
        .map(|(key, value)| (key.clone(), value.as_str().expect("a text").to_owned()))
        .collect()
}

/// What a run gave.
pub struct Run {
    pub picture: Picture,
    /// Time on the card, all passes together: the middle of the runs.
    pub took: Duration,
    /// The shortest of the runs: other programs use the card too.
    pub least: Duration,
    /// Each pass alone, the shortest of its runs.
    pub passes: Vec<Duration>,
}

pub struct Card {
    device: Arc<D3d11Device>,
    engine: SourceFilterEngine,
    software: bool,
    /// The shaders already compiled, by name.
    effects: Mutex<HashMap<String, Arc<Effect>>>,
}

impl Card {
    /// The software device of Windows.
    pub fn software() -> Self {
        let device = D3d11Device::create(AdapterPreference::Warp);
        Self::of(device.expect("WARP ships with Windows"), true)
    }

    /// The graphics card, when there is one.
    pub fn default_card() -> Option<Self> {
        D3d11Device::create(AdapterPreference::Default)
            .ok()
            .map(|device| Self::of(device, false))
    }

    fn of(device: Arc<D3d11Device>, software: bool) -> Self {
        let engine = SourceFilterEngine::new(device.clone()).expect("the engine starts");
        Self {
            device,
            engine,
            software,
            effects: Mutex::default(),
        }
    }

    pub fn is_software(&self) -> bool {
        self.software
    }

    pub fn name(&self) -> String {
        self.device.adapter().description.clone()
    }

    /// The shader `name`, compiled for the card once.
    pub fn effect(&self, name: &str) -> Arc<Effect> {
        let mut effects = self.effects.lock().expect("no test failed here");
        if let Some(effect) = effects.get(name) {
            return effect.clone();
        }
        let checked =
            EffectShader::new(&file(name)).unwrap_or_else(|error| panic!("{name}: {error}"));
        let bytecode = compile_effect(&checked).expect("the shader compiles");
        let effect = self.engine.effect(&bytecode);
        let effect = Arc::new(effect.expect("the card takes the shader"));
        effects.insert(name.to_owned(), effect.clone());
        effect
    }

    /// `source` with `values`, `time` seconds after the start, drawn `times`
    /// times. The picture given back has the room around it.
    pub fn run(&self, source: &Picture, values: &[(&str, &str)], time: f32, times: u32) -> Run {
        let params = params(values);
        let room = params[14][0] as u32;
        let (width, height) = (source.width + 2 * room, source.height + 2 * room);
        let edge = [room as f32 / width as f32, room as f32 / height as f32];
        let description = description();
        let passes = description["passes"].as_array().expect("passes");
        let effects: Vec<_> = passes
            .iter()
            .map(|pass| self.effect(pass["shader"].as_str().expect("a name")))
            .collect();

        let config = TexturePoolConfig {
            bind_flags: filter_output_bind_flags(),
            ..TexturePoolConfig::bgra8(4)
        };
        let pool = TexturePool::new(self.device.clone(), config).expect("a pool");
        let half = TexturePool::new(self.device.clone(), config).expect("a pool");
        let guard = self.device.lock_context();
        let original = upload_image(
            &guard,
            source.width,
            source.height,
            PixelFormat::Bgra8,
            &source.bgra(),
            source.width * 4,
        )
        .expect("the source goes to the card");
        let mut timer = GpuTimer::new(&self.device, 16).expect("a timer");
        let mut all = Vec::new();
        let mut each = vec![Duration::MAX; passes.len()];
        let mut last = None;
        // Each pass alone every other time: measuring them holds the card back.
        for turn in 0..times {
            let alone = turn % 2 == 1;
            let mut span = timer.begin(&guard).expect("timed").expect("a free span");
            let mut before = None;
            for (index, (pass, effect)) in passes.iter().zip(&effects).enumerate() {
                let shrink = pass["shrink"].as_u64().unwrap_or(1) as u32;
                let size = (width.div_ceil(shrink), height.div_ceil(shrink));
                let from = if shrink == 1 { &pool } else { &half };
                let output = from.acquire(size.0, size.1).expect("a texture");
                let constants = EffectParams {
                    size: [size.0 as f32, size.1 as f32],
                    time,
                    pass_index: index as u32,
                    edge,
                    margins: [if index == 0 { room as i32 } else { 0 }, room as i32],
                    params,
                    ..EffectParams::default()
                };
                let inputs = EffectInputs {
                    picture: before.as_ref().unwrap_or(&original),
                    original: &original,
                    before: None,
                    image: None,
                };
                self.engine
                    .effect_pass(&guard, effect, &constants, inputs, &output)
                    .expect("the pass runs");
                before = Some(output);
                if alone && index + 1 < passes.len() {
                    timer.end(&guard, span).expect("timed");
                    span = timer.begin(&guard).expect("timed").expect("a free span");
                }
            }
            guard.flush();
            timer.end(&guard, span).expect("timed");
            let spans = timer.wait_all(&guard).expect("timed").into_iter();
            if alone {
                for (least, took) in each.iter_mut().zip(spans) {
                    *least = took.unwrap_or(Duration::MAX).min(*least);
                }
            } else {
                all.extend(spans.flatten());
            }
            last = before;
        }
        let made = last.expect("a pass");
        let read = read_texture(&guard, made.texture()).expect("the picture comes back");
        let rgba = (0..read.height)
            .flat_map(|y| read.row(y).to_vec())
            .collect::<Vec<_>>()
            .as_chunks::<4>()
            .0
            .iter()
            .flat_map(|p| [p[2], p[1], p[0], p[3]])
            .collect();
        all.sort();
        Run {
            picture: Picture {
                width,
                height,
                rgba,
            },
            took: all.get(all.len() / 2).copied().unwrap_or_default(),
            least: all.first().copied().unwrap_or_default(),
            passes: each,
        }
    }
}
