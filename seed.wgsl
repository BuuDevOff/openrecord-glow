// Pass 0, at half the size: where the edge of the source is.
//
// A block of four pixels the edge goes through keeps, in four bytes: which of
// them it goes through, as an offset from the first, how far the edge is from the
// middle of that pixel, and which way the edge faces. The others are left empty.

// Transparent past the picture, so that a source that fills it has an edge too.
fn alpha(q: vec2i, full: vec2i) -> f32 {
  if (any(q < vec2i(0)) || any(q >= full)) { return 0.0; }
  return original_pixel(q).a;
}

// How far a straight edge is from the middle of a pixel it covers by `a`.
fn covered(n: vec2f, a: f32) -> f32 {
  let x = max(abs(n.x), abs(n.y));
  let y = min(abs(n.x), abs(n.y));
  let small = 0.5 * y / x;
  if (a < small) { return sqrt(2.0 * x * y * a) - 0.5 * (x + y); }
  if (a > 1.0 - small) { return 0.5 * (x + y) - sqrt(2.0 * x * y * (1.0 - a)); }
  return (a - 0.5) * x;
}

// Whether the edge between `a` and its neighbour `b` belongs to `a`: to the one
// nearest to half covered, and to the inner one when they are as near.
fn owns(a: f32, b: f32) -> bool {
  if ((a >= 0.5) == (b >= 0.5)) { return false; }
  let near = abs(b - 0.5) - abs(a - 0.5);
  return select(near > 0.002, near >= -0.002, a >= 0.5);
}

fn effect(uv: vec2f) -> vec4f {
  let full = vec2i(original_size());
  let block = vec2i(uv * size()) * 2;
  // The four pixels and those around them.
  var all: array<f32, 16>;
  var low = 1.0;
  var high = 0.0;
  for (var i = 0; i < 16; i++) {
    let a = alpha(block + vec2i(i % 4, i / 4) - 1, full);
    all[i] = a;
    low = min(low, a);
    high = max(high, a);
  }
  if (low >= 0.5 || high < 0.5) { return vec4f(0.0); }

  var best = vec4f(0.0);
  var nearest = 1e9;
  for (var i = 0; i < 4; i++) {
    let inner = vec2i(i % 2, i / 2);
    let at = 5 + inner.x + 4 * inner.y;
    let a = all[at];
    let l = all[at - 1];
    let r = all[at + 1];
    let u = all[at - 4];
    let d = all[at + 4];
    if (!(owns(a, l) || owns(a, r) || owns(a, u) || owns(a, d))) { continue; }
    let slope = 0.125 * vec2f(
      2.0 * (r - l) + all[at - 3] + all[at + 5] - all[at - 5] - all[at + 3],
      2.0 * (d - u) + all[at + 3] + all[at + 5] - all[at - 5] - all[at - 3]);
    let steep = length(slope);
    var out = 0.0;
    var turn = 0.0;
    if (steep > 0.05) {
      let n = -slope / steep;
      let sharp = smoothstep(0.25, 0.45, steep);
      out = mix(clamp((a - 0.5) / steep, -1.0, 1.0), covered(n, a), sharp);
      turn = fract(atan2(n.y, n.x) / 6.2831853 + 1.0);
    }
    let n = vec2f(cos(turn * 6.2831853), sin(turn * 6.2831853));
    let far = length(vec2f(inner) + n * out - 0.5);
    if (far < nearest) {
      nearest = far;
      let w = (1.0 + round(turn * 254.0) % 254.0) / 255.0;
      best = vec4f(vec3f(vec2f(inner) + 128.0, 128.0 + round(out * 100.0)) / 255.0 * w, w);
    }
  }
  return best;
}
