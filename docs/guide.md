# OR Glow: user guide

[Français](guide.fr.md)

## Put it on a source

1. Install OR Glow and turn it on in OpenRecord.
2. Select a source of your scene, then add OR Glow to its filters.
3. Take a preset, or set each part yourself.

The effect follows the transparency of the source. A logo, a text, a cut-out
camera or an overlay gets an outline of its own shape. A display, a game or a
camera has no transparency: its shape is its rectangle.

## Settings

| Setting | What it does |
|---|---|
| Outline | Outside the edge, inside it, or centered on it |
| Outline thickness | In pixels of the source, 0 to 100. 0: no outline |
| Outline softness | 0: a sharp line. 100: it fades over its whole thickness |
| Colors | One for each part, two along an angle, or all the hues. Two colors and all the hues also color the glow |
| Outline color | Its opacity counts too. The first of the two colors |
| Second color | With two colors |
| Angle of the colors | 0: left to right. 90: top to bottom |
| Glow | None, outside, inside, both sides, or neon |
| Glow size | In pixels, 1 to 100 |
| Glow color | With one color for each part. Its opacity is the strength of the glow |
| Shadow distance | In pixels, 0 to 200 |
| Shadow direction | 0: to the right. 90: down. 180: to the left. 270: up |
| Shadow blur | In pixels. 0: a sharp shadow |
| Shadow color and opacity | An opacity of 0 removes the shadow |
| Room around the source | In pixels, 0 to 256. See below |
| Movement | In turns a minute. 0: still |

**Neon** draws the outline with a nearly white middle and a halo on both sides.
It needs an outline of a few pixels.

**Movement** depends on the colors. One color for each part: the light goes down
and up once a turn. Two colors: their angle turns. All the hues: they go round.

## Room around the source

What is drawn outside the source needs room. If a glow or a shadow stops too soon,
raise this setting. Count at least:

- the outline thickness, for an outline outside, or half of it when centered;
- plus the glow size;
- for a shadow, the outline thickness, plus the distance, plus the blur.

More room is more pixels to draw: keep it as small as looks right. If you crop a
side of the source, the room of that side does not show.

## Presets

Neon violet, Soft shadow, Sticker, Hard shadow, RGB, Glass edge, Two-color halo,
Slow pulse. RGB and Slow pulse move. The others are still.
