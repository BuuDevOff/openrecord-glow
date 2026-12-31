// Pass 10, at full size: how much of the outline, the glow and the blurred shadow
// there is in each pixel. The distance to the edge is measured where the outline ends, and
// all over it when it is soft or neon. Anywhere else a rough one is enough.
//
// Out: how much outline; whether the pixel is outside, and how near it is to the
// middle of the line; how much glow; how much shadow, from a quarter up.

var<private> full: vec2i;

// Transparent past the picture, so that a source that fills it has an edge too.
fn alpha(q: vec2i) -> f32 {
  return select(0.0, original_pixel(q).a, all(q >= vec2i(0)) && all(q < full));
}

// The pixel of the edge the block `h` knows.
fn known(h: vec2i) -> vec2i {
  let c = pixel(h);
  let offset = vec2i(round(c.rg / c.a * 255.0)) - 128;
  return select(h * 4 + offset, vec2i(-9999), offset.x == -128);
}

// How far `p` is from the edge, 0 or more. From the nearest pixels of the edge the
// blocks know, it is followed to the point just under `p`, by shorter and shorter
// steps.
fn measured(p: vec2i, most: i32) -> f32 {
  let half = p / 4;
  let other = select(vec2i(-1), vec2i(1), (p & vec2i(3)) >= vec2i(2));
  var first = vec2i(-9999);
  var second = first;
  var nearest = 1e6;
  var next = 1e6;
  for (var i = 0; i < 4; i++) {
    let q = known(clamp(half + vec2i(i % 2, i / 2) * other, vec2i(0), vec2i(picture_size()) - 1));
    let v = vec2f(q - p);
    let far = dot(v, v);
    if (far < nearest) {
      next = nearest;
      second = first;
      nearest = far;
      first = q;
    } else if (far < next && any(q != first)) {
      next = far;
      second = q;
    }
  }

  var q = first;
  var foot = first;
  // When nothing better is found, as in a point narrower than a pixel.
  var away = max(sqrt(nearest) - 0.5, 0.0);
  var best = 1e3;
  var pace = 4.0;
  var under = false;
  var tries = 0;
  for (var i = 0; i < most; i++) {
    // The edge in the pixel `q`, from the nine around it.
    // Nothing past the picture: which of the three columns and rows are in it.
    let cx = vec3f(vec3u(vec3i(q.x) + vec3i(-1, 0, 1)) < vec3u(u32(full.x)));
    let cy = vec3f(vec3u(vec3i(q.y) + vec3i(-1, 0, 1)) < vec3u(u32(full.y)));
    let a = original_pixel(q).a * cx.y * cy.y;
    let lu = original_pixel(q + vec2i(-1, -1)).a * cx.x * cy.x;
    let ru = original_pixel(q + vec2i(1, -1)).a * cx.z * cy.x;
    let ld = original_pixel(q + vec2i(-1, 1)).a * cx.x * cy.z;
    let rd = original_pixel(q + vec2i(1, 1)).a * cx.z * cy.z;
    let l = original_pixel(q - vec2i(1, 0)).a * cx.x * cy.y;
    let r = original_pixel(q + vec2i(1, 0)).a * cx.z * cy.y;
    let u = original_pixel(q - vec2i(0, 1)).a * cx.y * cy.x;
    let d = original_pixel(q + vec2i(0, 1)).a * cx.y * cy.z;
    var n = -vec2f(2.0 * (r - l) + ru + rd - lu - ld, 2.0 * (d - u) + ld + rd - lu - ru);
    let steep = length(n);
    n = n / max(steep, 0.001);
    // Along the way the edge faces, the pixel nearest to half covered.
    let side = abs(n.x) > abs(n.y);
    let ahead = select(d, r, side);
    let behind = select(u, l, side);
    let up = select(vec2i(0, 1), vec2i(1, 0), side);
    let x = abs(a - 0.5) - select(0.0, 0.002, a >= 0.5);
    let y = abs(ahead - 0.5) - select(0.0, 0.002, ahead >= 0.5);
    let z = abs(behind - 0.5) - select(0.0, 0.002, behind >= 0.5);
    let there = min(a, min(ahead, behind)) < 0.8 && max(a, max(ahead, behind)) > 0.2;
    if (there && min(y, z) + 0.001 < x && i < most - 1 && steep > 0.4) {
      q += select(-up, up, y < z);
      continue;
    }
    let sharp = smoothstep(2.0, 3.6, steep);
    // How far a straight edge is from the middle of a pixel it covers by `a`.
    let long = max(abs(n.x), abs(n.y));
    let short = min(abs(n.x), abs(n.y));
    let less = min(a, 1.0 - a);
    let straight = select((0.5 - less) * long, 0.5 * (long + short) - sqrt(2.0 * long * short * less), less * long < 0.5 * short);
    let out = mix(clamp((a - 0.5) * 8.0 / max(steep, 0.4), -1.0, 1.0), select(-straight, straight, a > 0.5), sharp);
    let v = vec2f(p - q);
    let across = dot(v, n) - out;
    let along = dot(v, vec2f(-n.y, n.x));
    let far = length(vec2f(across, along));
    if (there && steep > 0.4 && far < best) {
      best = far;
      foot = q;
      // The edge goes on to the point just under `p` when the source is half
      // there. Past a corner it is not, and the corner is what counts.
      let point = vec2f(p) - n * across;
      // How much the source covers that point, from the nine pixels already read.
      let at = clamp(point - vec2f(q), vec2f(-1.0), vec2f(1.0));
      let low = at < vec2f(0.0);
      let part = select(at, at + 1.0, low);
      let rows = vec3f(
        mix(select(u, lu, low.x), select(ru, u, low.x), part.x),
        mix(select(a, l, low.x), select(r, a, low.x), part.x),
        mix(select(d, ld, low.x), select(rd, d, low.x), part.x));
      let half_there = mix(select(rows.y, rows.x, low.y), select(rows.z, rows.y, low.y), part.y);
      let border = any(point < vec2f(-0.4)) || any(point > vec2f(full) - 0.6);
      under = abs(along) < 1.1 && half_there > 0.2 && (half_there < 0.8 || border);
      away = select(far, abs(across), under);
      if (abs(along) < 0.6) { break; }
      let ahead_by = clamp(along, -pace, pace);
      q = vec2i(floor(vec2f(q) + n * out + vec2f(-n.y, n.x) * ahead_by + 0.5));
    } else if (pace > 1.0) {
      pace *= 0.5;
      q = foot + vec2i(round(normalize(vec2f(q - foot) + 0.001) * pace));
    } else if (tries == 0 && !under && next < 1e6) {
      // By a corner, one way along the edge may stop before it: the other then.
      tries = 1;
      pace = 2.0;
      q = second;
    } else {
      break;
    }
  }
  return away;
}

// How much of a line `thick` wide there is at `x` from where it starts.
fn band(x: f32, thick: f32, soft: f32) -> f32 {
  let c = clamp((thick + 0.5 - x) / (1.0 + soft * thick), 0.0, 1.0);
  return mix(c, c * c * (3.0 - 2.0 * c), soft);
}

fn effect(uv: vec2f) -> vec4f {
  full = vec2i(original_size());
  let p = vec2i(uv * size());
  let place = param(0u).x;
  let thick = param(1u).x;
  let soft = param(2u).x * 0.01;
  let glow = param(7u).x;
  let neon = glow == 4.0;
  let out = thick * select(select(0.5, 0.0, place == 1.0), 1.0, place == 0.0);
  let small = 4.0 * picture_size();

  // The blurred shadow. A sharp one is made by the last pass, from the outline.
  var shade = 0.0;
  if (param(13u).a > 0.0) {
    let fall = param(11u).x * 0.017453293;
    let from_here = param(10u).x * vec2f(cos(fall), sin(fall));
    shade = (picture((vec2f(p) + 0.5 - from_here) / small).a - 0.25) / 0.75;
  }

  var line = 0.0;
  var outside = 1.0;
  var middle = 0.0;
  if (thick > 0.0 || glow > 0.0) {
    let a = alpha(p);
    let within = a >= 0.5;
    let end = select(out, thick - out, within);
    // Never less than the distance, and 6 more at most.
    let rough = length(vec2f(known(clamp(p / 4, vec2i(0), vec2i(picture_size()) - 1)) - p));
    let through = within && a < 0.99 && rough < 8.0;
    let near = rough > end - 2.0 || soft > 0.0 || neon;
    line = select(0.0, 1.0, rough < end);
    if (within) {
      line = select(0.0, 1.0, rough < max(end, 3.0) || end == 0.0);
      outside = select(1.0, 0.0, rough >= 8.0);
    }
    if ((end > 0.0 && near && rough < end + 7.0) || through) {
      // In the middle of a wide soft line, less than a pixel does not show.
      let far = measured(p, select(12, 3, soft * end > 16.0 && rough < end - 4.0 && rough > 6.0));
      if (end > 0.0) { line = band(far, end, soft); }
      if (within && far > 1.5) { outside = 0.0; }
      if (neon && thick > 0.0) {
        let s = select(far, -far, within);
        middle = 1.0 - smoothstep(0.2, 1.0, abs(s - out + 0.5 * thick) / (0.5 * thick));
      }
    } else if (end > 0.0 && rough >= end + 7.0) {
      line = 0.0;
    }
  }

  var light = 0.0;
  if (glow > 0.0) {
    let c = picture((vec2f(p) + 0.5) / small);
    light = c.b / c.a;
  }
  let w = 0.25 + 0.75 * clamp(shade, 0.0, 1.0);
  return vec4f(vec3f(line, (128.0 * outside + 127.0 * middle) / 255.0, light) * w, w);
}
