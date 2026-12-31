// Passes 1 to 7, at half the size: each block learns the nearest edge, by jump
// flooding. It asks its eight neighbours next to it, then 32 blocks away, 16, 8,
// 4, 2 and 1.
//
// The offset to the pixel of the edge is kept in one byte for x and one for y,
// so an edge is known up to 127 pixels away.

fn effect(uv: vec2f) -> vec4f {
  let at = vec2i(uv * size());
  let own = pixel(at);
  let index = pass_index();
  let jump = select(i32(128u >> index), 1, index == 1u);
  // No edge further than this is drawn from: the outline, and the tight part of
  // the neon. A longer jump would find nothing of use.
  let neon = select(0.0, 0.6 * param(8u).x, param(7u).x == 4.0);
  if (f32(2 * jump) > param(1u).x + neon + 4.0) { return own; }
  let full = vec2i(size());
  var best = own;
  var nearest = 1e9;
  for (var i = 0; i < 9; i++) {
    let step = (vec2i(i % 3, i / 3) - 1) * jump;
    let spot = at + step;
    if (any(spot < vec2i(0)) || any(spot >= full)) { continue; }
    let c = pixel(spot);
    if (c.a <= 0.0) { continue; }
    let kept = round(c.rgb / c.a * 255.0) - 128.0;
    let offset = kept.xy + vec2f(2 * step);
    if (any(abs(offset) > vec2f(127.0))) { continue; }
    let turn = (c.a * 255.0 - 1.0) / 254.0 * 6.2831853;
    // From the middle of the block.
    let edge = offset + vec2f(cos(turn), sin(turn)) * kept.z * 0.01 - 0.5;
    let far = dot(edge, edge);
    if (far < nearest) {
      nearest = far;
      best = vec4f(vec3f(offset + 128.0, kept.z + 128.0) / 255.0 * c.a, c.a);
    }
  }
  return best;
}
