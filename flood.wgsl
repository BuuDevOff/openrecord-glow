// Passes 1 to 6, at a quarter of the size: each block learns the nearest edge, by
// jump flooding. It asks its eight neighbours next to it, then 16 blocks away, 8,
// 4, 2 and 1.
//
// The offset to the pixel of the edge is kept in one byte for x and one for y,
// so an edge is known up to 127 pixels away.

fn effect(uv: vec2f) -> vec4f {
  let full = size();
  let at = vec2i(uv * full);
  let index = pass_index();
  let jump = select(i32(64u >> index), 1, index == 1u);
  // An edge further than the outline is thick is of no use.
  if (f32(4 * jump) > param(1u).x + 8.0) { return pixel(at); }
  var best = vec2f(0.0);
  var nearest = 1e9;
  for (var i = 0; i < 9; i++) {
    let step = (vec2i(i % 3, i / 3) - 1) * jump;
    let spot = at + step;
    let c = pixel(spot);
    let offset = round(c.rg * 255.0) - 128.0 + 4.0 * vec2f(step);
    // From the middle of the block.
    let far = dot(offset - 1.5, offset - 1.5);
    let there = c.a > 0.0 && all(spot >= vec2i(0)) && all(vec2f(spot) < full);
    if (there && far < nearest && all(abs(offset) <= vec2f(127.0))) {
      nearest = far;
      best = offset;
    }
  }
  if (nearest > 1e8) { return vec4f(0.0); }
  return vec4f((best + 128.0) / 255.0, 0.0, 1.0);
}
