//! Draws the pictures of the listing: drawings of this repository, through the
//! effect on the graphics card, on plain backgrounds.
//!
//! `cargo run --example pictures`, with a folder to put them elsewhere.
#![cfg(windows)]

use std::path::Path;

use openrecord_glow::{preset, Card, Picture};
use resvg::{tiny_skia, usvg};

fn drawing(name: &str) -> Picture {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(name);
    let bytes = std::fs::read(path).expect("the drawing is there");
    let tree = usvg::Tree::from_data(&bytes, &usvg::Options::default()).expect("an SVG");
    let size = tree.size().to_int_size();
    let mut made = tiny_skia::Pixmap::new(size.width(), size.height()).expect("a picture");
    resvg::render(&tree, tiny_skia::Transform::default(), &mut made.as_mut());
    let rgba = made.pixels().iter().flat_map(|pixel| {
        let c = pixel.demultiply();
        [c.red(), c.green(), c.blue(), c.alpha()]
    });
    Picture {
        width: size.width(),
        height: size.height(),
        rgba: rgba.collect(),
    }
}

/// `top` over `under`, its middle at `middle`.
fn place(under: &mut Picture, top: &Picture, middle: (u32, u32)) {
    for y in 0..top.height {
        for x in 0..top.width {
            let at_x = (middle.0 + x).checked_sub(top.width / 2);
            let at_y = (middle.1 + y).checked_sub(top.height / 2);
            let (Some(at_x), Some(at_y)) = (at_x, at_y) else {
                continue;
            };
            if at_x >= under.width || at_y >= under.height {
                continue;
            }
            let [r, g, b, a] = top.at(x, y);
            let i = ((at_y * under.width + at_x) * 4) as usize;
            for (slot, part) in under.rgba[i..i + 3].iter_mut().zip([r, g, b]) {
                let (new, old, a) = (u32::from(part), u32::from(*slot), u32::from(a));
                *slot = ((new * a + old * (255 - a) + 127) / 255) as u8;
            }
        }
    }
}

const DARK: [u8; 3] = [0x12, 0x10, 0x1c];
const LIGHT: [u8; 3] = [0xe9, 0xe7, 0xf2];
const BLUE: [u8; 3] = [0x2b, 0x3a, 0x67];
const GREEN: [u8; 3] = [0x14, 0x53, 0x5a];

/// Each preset, on what it is shown, and over which color.
const TILES: [(&str, &str, [u8; 3]); 8] = [
    ("Neon violet", "word", DARK),
    ("Sticker", "ghost", BLUE),
    ("RGB", "hills", DARK),
    ("Soft shadow", "ghost", LIGHT),
    ("Glass edge", "panel", GREEN),
    ("Two-color halo", "ghost", DARK),
    ("Hard shadow", "word", LIGHT),
    ("Slow pulse", "hills", DARK),
];

fn main() {
    let folder = std::env::args().nth(1).unwrap_or_else(|| "listing".into());
    let folder = Path::new(&folder);
    let card = Card::default_card().unwrap_or_else(Card::software);
    drawing("listing/logo.svg").save(&folder.join("logo.png"));
    let sheets = [("banner.png", &TILES[..6]), ("more.png", &TILES[4..])];
    for (file, tiles) in sheets {
        let columns = if tiles.len() == 6 { 3 } else { 2 };
        let rows = tiles.len() as u32 / columns;
        let (wide, high) = (1600 / columns, 900 / rows);
        let mut sheet = Picture::new(1600, 900, |x, y| {
            let tile = (y / high) * columns + (x / wide).min(columns - 1);
            let [r, g, b] = tiles[tile as usize].2;
            [r, g, b, 255]
        });
        for (at, (name, source, _)) in tiles.iter().enumerate() {
            let values = preset(name);
            let values: Vec<_> = values.iter().map(|(k, v)| (&**k, &**v)).collect();
            let source = drawing(&format!("examples/art/{source}.svg"));
            let made = card.run(&source, &values, 0.0, 1).picture;
            let at = at as u32;
            let middle = (
                (at % columns) * wide + wide / 2,
                (at / columns) * high + high / 2,
            );
            place(&mut sheet, &made, middle);
        }
        sheet.save(&folder.join(file));
    }
}
