# OR Glow

An effect for [OpenRecord](https://openrecord.studio): outlines, shadows, glows
and neon around the sources of your scene, drawn on the graphics card.

![Six presets of the effect](listing/banner.png)

- An outline outside, inside or centered, 1 to 100 pixels, sharp or soft.
- A shadow with its distance, direction, blur and opacity.
- A glow outside, inside or on both sides, or neon: a bright line and its halo.
- One color for each part, two along an angle, or all the hues.
- Still, or moving slowly. A still effect is not drawn again while its source
  does not change.
- 8 presets. Settings in English and French.

It follows the transparency of the source: a logo or a text gets an outline of its
own shape, a display or a game one of its rectangle.

How to use it: [English](docs/guide.md), [français](docs/guide.fr.md).

## Install

Needs an OpenRecord version after 1.0.0-beta.1 (host API 0.1.4). Install the
plugin, turn it on, then add it to the filters of a source. It asks for one permission: to filter video on the graphics card. No program runs.

## How it is made

`effect.json` names the passes, the settings and the presets. The six WGSL files
are run by OpenRecord.

| Pass | File | Size | What it does |
|---|---|---|---|
| 0 | [`seed.wgsl`](seed.wgsl) | a quarter | finds the blocks of 4 by 4 pixels the edge goes through |
| 1 to 6 | [`flood.wgsl`](flood.wgsl) | a quarter | jump flooding: each block learns the nearest pixel of the edge |
| 7 | [`shape.wgsl`](shape.wgsl) | a quarter | the shapes that glow and cast the shadow |
| 8, 9 | [`blur.wgsl`](blur.wgsl) | a quarter | a Gaussian blur across, then down |
| 10 | [`line.wgsl`](line.wgsl) | full | measures the distance to the edge where the outline ends |
| 11 | [`light.wgsl`](light.wgsl) | full | the colors, and all put together |

A pass gives four bytes a pixel. The offset to the nearest pixel of the edge takes
one byte each way, so an edge is known up to 127 pixels away, whatever the size of
the source. The other two bytes hold the two blurred shapes.

What costs is kept small. The edge is looked for, and the glow and the shadow are
blurred, at a quarter of the size: a sixteenth of the pixels. A step of the flooding
that jumps further than the outline is thick copies its pixel and reads nothing
else. At full size, the exact distance is measured from the transparency of the
source itself, in a band a few pixels wide around the place the outline ends, and
all over a soft or neon line; everywhere else the rough distance of the blocks is
enough. Growing the shape one pixel at a time would need a pass a pixel, and
separable growth gives squares or octagons.

## Checked

`cargo test` runs the passes on the software device of Windows and on the graphics
card. The errors it allows:

| What | Allowed | Measured |
|---|---|---|
| Outline of 1 to 100 pixels, round shapes of 160 pixels, part of a pixel | 0.25 at 1 pixel, 0.2 above | 0.06 |
| The same on straight sides | 0.25 at 1 pixel, 0.2 above | 0.21 at 1 pixel, 0.08 above |
| The same around a sharp corner that falls inside a pixel | 0.9 | 0.74 |
| Outline around a disc of 1800 pixels, at 3840 x 2160 | 0.2 | 0.19 |
| A blurred shadow one sigma out, against the Gaussian: blur under 8 | 0.07 of the opacity | 0.065 |
| blur of 8 to 20 | 0.02 | 0.018 |
| blur of 20 and more | 0.01 | 0.004 |
| Colors of the source, of a sharp shadow and of an outline, of 255 | 2 | within it |

It also checks the edges for dark fringes, that a sharp shadow has the shape of the
source and its outline, and that an effect without movement gives the same picture
at any time.

## Measured

`cargo run --release --example times` on an RTX 3090 Ti, Windows 11, 2026-12-31. The
source is full of discs. Time on the card for all the passes, middle of 60 runs,
while other programs used the card and the processor:

| | 1920 x 1080 | 2560 x 1440 | 3840 x 2160 |
|---|---|---|---|
| Soft shadow | 0.22 ms | 0.30 ms | 0.58 ms |
| Hard shadow | 0.26 ms | 0.42 ms | 0.87 ms |
| Sticker | 0.29 ms | 0.45 ms | 1.18 ms |
| Glass edge | 0.32 ms | 0.50 ms | 1.04 ms |
| Slow pulse | 0.33 ms | 0.50 ms | 1.03 ms |
| RGB | 0.35 ms | 0.52 ms | 1.28 ms |
| Two-color halo | 0.35 ms | 0.54 ms | 1.36 ms |
| Neon violet | 0.39 ms | 0.58 ms | 1.41 ms |
| Everything at its most, 256 pixels of room | 0.69 ms | 1.06 ms | 2.50 ms |

That is for each new picture of the source, or each picture of the scene when the
effect moves. The table is one run. Over four runs the middle moved with what else
used the card: at 3840 x 2160 Neon violet gave 1.17 to 1.51 ms and everything at
its most 2.39 to 2.92 ms, their shortest drawings 1.16 and 2.04 ms; at 1920 x 1080
Neon violet gave 0.37 to 0.39 ms, and 0.67 ms once.

Reading and compiling the shaders, on the processor, once: `line.wgsl` took 0.30 to
0.35 seconds, each of the five others 0.03 to 0.11, 0.6 seconds together.

## Limits

- The edge is where the source is half transparent. A source more transparent than
  that all over has no outline and no glow. It still has a shadow.
- Strokes thinner than a pixel can be missed.
- Around a sharp corner that falls inside a pixel, the outline was up to 0.74 pixel
  off. A narrow point is cut about a pixel and a half short.
- The glow and the blurred shadow are made at a quarter of the size. Their blur is
  never narrower than about 2 pixels, and a shadow blur of 4 to 8 follows the
  Gaussian less closely: see "Checked". A shadow blur under 4 is mixed with the
  sharp shadow.
- The tight part of the neon is narrower with an outline thicker than about 60 pixels.
- What passes the room around the source is cut: see the guide.
- The tests run on Windows, with Direct3D 11. The effect has not been tried on Linux
  or macOS, nor in a stream or a recording.

## Licence

[MIT](LICENSE). The drawings in the pictures and the logo are part of this
repository.
