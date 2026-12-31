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

`effect.json` names the passes, the settings and the presets. The five WGSL files
are run by OpenRecord.

| Pass | File | What it does |
|---|---|---|
| 0 | [`seed.wgsl`](seed.wgsl) | at half the size, finds the edge, to a part of a pixel |
| 1 to 7 | [`flood.wgsl`](flood.wgsl) | at half the size, jump flooding: each block of four pixels learns the nearest edge |
| 8 | [`shape.wgsl`](shape.wgsl) | at half the size, the shapes that glow and cast the shadow |
| 9, 10 | [`blur.wgsl`](blur.wgsl) | at half the size, a Gaussian blur across, then down |
| 11 | [`light.wgsl`](light.wgsl) | at full size, measures the distance to the edge and puts all together |

A pass gives four bytes a pixel. The offset to the nearest edge takes one byte each
way, so an edge is known up to 127 pixels away, whatever the size of the source.
The other two bytes hold where the edge goes through the pixel and which way it
faces, then the two blurred shapes. The distance is not kept in a texture: the
last pass measures it, for each pixel, from the edge of the source at full size, so
half the size does not show. Growing the shape one pixel at a time
would need a pass a pixel, and separable growth gives squares or octagons.

## Checked

`cargo test` runs the passes on the software device of Windows and on the graphics
card. It compares outlines of 1 to 100 pixels with shapes whose edge is known
exactly, and checks the shadow, the width of the blur, the edges for dark
fringes, and that an effect without movement gives the same picture at any time.

## Measured

`cargo run --example times` on an RTX 3090 Ti, Windows 11, 2026-12-31. The source is
full of discs. Time on the card for all the passes, middle of 60 runs, while other
programs used the card:

| | 1920 x 1080 | 2560 x 1440 | 3840 x 2160 |
|---|---|---|---|
| Sticker | 0.81 ms | 1.34 ms | 2.80 ms |
| Soft shadow | 1.02 ms | 1.86 ms | 4.06 ms |
| Neon violet | 1.31 ms | 2.58 ms | 5.14 ms |
| RGB | 1.13 ms | 2.07 ms | 4.44 ms |
| Everything at its most, 256 pixels of room | 3.43 ms | 5.59 ms | 11.14 ms |

That is for each new picture of the source, or each picture of the scene when the
effect moves. Reading and compiling the shaders took 3.9 seconds, on the processor,
once.

## Limits

- The edge is where the source is half transparent. A source more transparent than
  that all over has no outline and no glow. It still has a shadow.
- Strokes thinner than a pixel can be missed.
- Around a sharp corner that falls inside a pixel, the outline was up to 0.82 pixel
  off. On round shapes and straight sides it was up to 0.21 pixel off. A narrow point
  is cut about a pixel and a half short.
- The tight part of the neon is narrower with an outline thicker than about 60 pixels.
- What passes the room around the source is cut: see the guide.
- The tests run on Windows, with Direct3D 11. The effect has not been tried on Linux
  or macOS.

## Licence

[MIT](LICENSE). The drawings in the pictures and the logo are part of this
repository.
