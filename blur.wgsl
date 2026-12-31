// Passes 8 and 9, at a quarter of the size: a Gaussian blur across, then down, of
// the two shapes, each by its own amount. The offset to the edge goes through.
// The second pass gives how strong the glow is instead of its shape.

fn effect(uv: vec2f) -> vec4f {
  let full = vec2i(size());
  let at = vec2i(uv * size());
  let own = pixel(at);
  let kept = own.rgb / own.a;
  let across = pass_index() == 8u;
  let glow = param(7u).x;
  let big = param(8u).x / 2.5;
  // In pixels of this size. Making the picture smaller and larger blurs by
  // itself: that much is taken off.
  let spread = vec2f(select(0.0, big, glow > 0.0), select(0.0, param(12u).x * 0.5, param(13u).a > 0.0));
  let wide = sqrt(max(spread * spread - 2.7, vec2f(0.0))) * 0.25;
  let fall = vec2f(-0.5) / max(wide * wide, vec2f(0.0001));
  // Narrower than a pixel of this size, a Gaussian read at each pixel is too
  // narrow: three pixels with the same variance then.
  let few = wide < vec2f(0.7);
  let beside = wide * wide / (2.0 - 2.0 * min(wide * wide, vec2f(0.49)));
  let reach = i32(ceil(2.6 * max(wide.x, wide.y)));
  let step = select(vec2i(0, 1), vec2i(1, 0), across);
  // The halo of the neon is a narrow glow in a wide one.
  let narrow = select(0.0, 2.0, glow == 4.0);
  var sum = vec2f(0.0);
  var total = vec2f(0.0);
  for (var i = -reach; i <= reach; i++) {
    let x = f32(i * i);
    var weight = select(exp(fall * x), select(vec2f(0.0), select(beside, vec2f(1.0), i == 0), abs(i) <= 1), few);
    weight.x += narrow * exp(fall.x * 14.0 * x);
    total += weight;
    let spot = at + step * i;
    let c = pixel(spot);
    if (all(spot >= vec2i(0)) && all(spot < full)) {
      sum += weight * vec2f(c.b / c.a, (c.a - 0.25) / 0.75);
    }
  }
  sum = sum / total;
  if (!across && glow > 0.0) {
    // What the blur leaves at the edge itself: a half for one shape, less for the
    // two sides of a line.
    let left = 0.25 + 0.5 / (1.0 + exp(1.7 * param(1u).x / max(big, 0.5)));
    var light = min(sum.x, 1.0 - sum.x) / left;
    if (glow == 1.0) { light = 2.0 * sum.x; }
    if (glow == 2.0) { light = 2.0 - 2.0 * sum.x; }
    sum.x = clamp(light, 0.0, 1.0);
  }
  let w = 0.25 + 0.75 * sum.y;
  return vec4f(vec3f(kept.xy, sum.x) * w, w);
}
