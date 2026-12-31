// Pass 0, at a quarter of the size: where the edge of the source is.
//
// A block of 4 by 4 pixels the edge goes through keeps the offset from its first
// pixel to the one just inside the edge, of those the nearest to its middle. The
// others are left empty.

fn effect(uv: vec2f) -> vec4f {
  let full = vec2i(original_size());
  let block = vec2i(uv * size()) * 4;
  // One bit for each pixel of the block, and of the column and the row before it:
  // whether the source covers half of it.
  var inside = 0u;
  for (var i = 0; i < 25; i++) {
    let q = block + vec2i(i % 5, i / 5) - 1;
    if (original_pixel(q).a >= 0.5 && all(q >= vec2i(0)) && all(q < full)) {
      inside |= 1u << u32(i);
    }
  }
  // Nothing past the picture: its last column and row are edges when covered.
  let ends = full - 1 - block;
  if (inside == 0u || (inside == 0x1ffffffu && all(ends > vec2i(3)))) { return vec4f(0.0); }

  var best = vec2f(0.0);
  var nearest = 1e9;
  for (var i = 0; i < 32; i++) {
    let at = vec2i((i / 2) % 4, i / 8);
    let place = u32(at.x + 1 + 5 * (at.y + 1));
    // The pixel before it on the row, then on the column.
    let back = select(vec2i(1, 0), vec2i(0, 1), i % 2 == 1);
    let own = (inside >> place) & 1u;
    let other = (inside >> (place - u32(back.x + 5 * back.y))) & 1u;
    if (own == other && (own == 0u || all(at != ends))) { continue; }
    let q = vec2f(select(at - back, at, own == 1u));
    let far = dot(q - 1.5, q - 1.5);
    if (far < nearest) {
      nearest = far;
      best = q;
    }
  }
  if (nearest > 1e8) { return vec4f(0.0); }
  return vec4f((best + 128.0) / 255.0, 0.0, 1.0);
}
