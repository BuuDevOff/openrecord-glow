// Passes 9 and 10, at half the size: a Gaussian blur across, then down, of the
// two shapes, each by its own amount. The offset to the edge goes through.

fn effect(uv: vec2f) -> vec4f {
  let at = vec2i(uv * size());
  let own = pixel(at);
  let kept = own.rgb / own.a;
  let across = pass_index() == 9u;
  // In pixels of this size. Halving and doubling the size blur by themselves:
  // that much is taken off.
  let glow = select(0.0, param(8u).x / 2.5, param(7u).x > 0.0);
  let shade = select(0.0, param(12u).x * 0.5, param(13u).a > 0.0);
  let wide = sqrt(max(vec2f(glow, shade) * vec2f(glow, shade) - 0.75, vec2f(0.0))) * 0.5;
  let fall = vec2f(-0.5) / max(wide * wide, vec2f(0.0001));
  let reach = i32(ceil(3.0 * max(wide.x, wide.y)));
  let full = vec2i(size());
  let step = select(vec2i(0, 1), vec2i(1, 0), across);
  var sum = vec2f(0.0);
  var total = vec2f(0.0);
  for (var i = -reach; i <= reach; i++) {
    let weight = exp(fall * f32(i * i));
    total += weight;
    let spot = at + step * i;
    if (any(spot < vec2i(0)) || any(spot >= full)) { continue; }
    let c = pixel(spot);
    sum += weight * vec2f(c.b / c.a, (c.a * 255.0 - 1.0) / 254.0);
  }
  sum = sum / total;
  let w = (1.0 + round(sum.y * 254.0)) / 255.0;
  return vec4f(vec3f(kept.xy, sum.x) * w, w);
}
