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

You need a version of OpenRecord with effects on the graphics card (host API
0.1.4). Install the plugin, turn it on, then add it to the filters of a source.
It asks for one permission: to filter video on the graphics card. No program runs.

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

@@TIMES@@

## Limits

- The edge is where the source is half transparent. A source more transparent than
  that all over has no outline and no glow. It still has a shadow.
- Strokes thinner than a pixel can be missed.
- A sharp corner that falls inside a pixel is known to about half a pixel.
- The tight part of the neon is narrower with an outline thicker than about 60 pixels.
- What passes the room around the source is cut: see the guide.
- The tests run on Windows, with Direct3D 11. The effect has not been tried on Linux
  or macOS.

## Licence

[MIT](LICENSE). The drawings in the pictures and the logo are part of this
repository.
