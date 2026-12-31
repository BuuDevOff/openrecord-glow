// Pass 11: the shadow, the glow, the outline and the source, put together.
//
// param: 0 place of the outline, 1 thickness, 2 softness, 3 paint, 4 color,
// 5 second color, 6 angle, 7 glow, 8 its size, 9 its color, 10 distance of the
// shadow, 11 its direction, 12 its blur, 13 its color, 14 room, 15 speed.

const TURN = 6.2831853;

// The size of the picture, read once.
var<private> full: vec2f;

// Transparent past the picture, so that a source that fills it has an edge too.
fn alpha(q: vec2i) -> f32 {
  if (any(q < vec2i(0)) || any(vec2f(q) >= full)) { return 0.0; }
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

struct Edge {
  // How far it is, less than 0 when just inside.
  away: f32,
  // How far the point of the edge nearest to the middle of the pixel is.
  far: f32,
  // Which way the edge faces.
  n: vec2f,
  // The point of the edge nearest to the middle of the pixel.
  point: vec2f,
  // How far along the edge `p` is from that point.
  along: f32,
}

// The edge that goes through the pixel `q`, seen from `p`.
fn edge_in(p: vec2f, q: vec2i) -> Edge {
  let a = alpha(q);
  let lu = alpha(q + vec2i(-1, -1));
  let ru = alpha(q + vec2i(1, -1));
  let ld = alpha(q + vec2i(-1, 1));
  let rd = alpha(q + vec2i(1, 1));
  let wide = alpha(q + vec2i(1, 0)) - alpha(q - vec2i(1, 0));
  let high = alpha(q + vec2i(0, 1)) - alpha(q - vec2i(0, 1));
  let slope = 0.125 * vec2f(2.0 * wide + ru + rd - lu - ld, 2.0 * high + ld + rd - lu - ru);
  let steep = length(slope);
  let v = p - vec2f(q);
  // A line one pixel wide faces both ways.
  if (steep <= 0.05) { return Edge(length(v) - (a - 0.5), length(v), vec2f(0.0), vec2f(q), 0.0); }
  let n = -slope / steep;
  // 0.5 across a sharp edge, less across a soft one.
  let sharp = smoothstep(0.25, 0.45, steep);
  let out = mix(clamp((a - 0.5) / steep, -1.0, 1.0), covered(n, a), sharp);
  let across = dot(v, n) - out;
  let along = dot(v, vec2f(-n.y, n.x));
  let far = length(vec2f(across, along));
  let point = vec2f(q) + n * out;
  if (abs(along) < 1.1) {
    // The edge goes on to the point just under `p` when the source is half there
    // at that point. Past a corner it is not, and the corner is what counts.
    let foot = point + vec2f(-n.y, n.x) * along;
    let there = original((foot + 0.5) / full).a;
    let border = any(foot < vec2f(-0.4)) || any(foot > full - 0.6);
    if (there > 0.2 && (there < 0.8 || border)) {
      return Edge(select(abs(across), across, abs(across) < 1.5), far, n, point, along);
    }
  }
  return Edge(far, far, n, point, along);
}

// The pixel by `foot` nearest to half covered, along the way `n` faces. Far away
// when there is nothing there: past a corner.
fn settled(foot: vec2f, n: vec2f) -> vec2i {
  let q = vec2i(floor(foot + 0.5));
  let step = select(vec2i(0, 1), vec2i(1, 0), abs(n.x) > abs(n.y));
  var best = q;
  var nearest = 1e9;
  var least = 1.0;
  var most = 0.0;
  for (var i = -1; i <= 1; i++) {
    let a = alpha(q + step * i);
    least = min(least, a);
    most = max(most, a);
    // Of two as near, the inner one.
    let near = abs(a - 0.5) - select(0.0, 0.002, a >= 0.5) + 0.0005 * f32(abs(i));
    if (near < nearest) {
      nearest = near;
      best = q + step * i;
    }
  }
  return select(vec2i(-9999), best, least < 0.8 && most > 0.2);
}

// The edge nearest to `p`, from the pixels `first` and `second`: from there it is
// followed to the point just under `p`. `second` counts when `two`.
//
// One loop, with one call of `edge_in`: Direct3D's compiler copies a function at
// each call, and is slow with many.
fn followed(p: vec2f, first: vec2i, second: vec2i, two: bool, steps: i32) -> Edge {
  var q = first;
  var found: Edge;
  var other_way: Edge;
  var starting = true;
  var turned = false;
  var pace = 1.5;
  for (var i = 0; i < steps; i++) {
    var next = q;
    if (!starting) {
      let n = found.n;
      next = settled(found.point + vec2f(-n.y, n.x) * clamp(found.along, -pace, pace), n);
    }
    let same = !starting && all(next == q);
    if (!same && next.x > -9000) {
      let seen = edge_in(p, next);
      if (starting || seen.far < found.far) {
        q = next;
        found = seen;
        starting = false;
        continue;
      }
    }
    if (!same && pace > 1.0) {
      // Too far, such as past a corner: one pixel then.
      pace = 0.9;
      continue;
    }
    // By a corner, one way along the edge may stop before it: the other then.
    if (turned || !two || abs(found.along) <= 1.0) { break; }
    turned = true;
    other_way = found;
    q = second;
    starting = true;
    pace = 1.5;
  }
  if (turned && (starting || other_way.far < found.far)) { return other_way; }
  return found;
}

// How far `p` is from the edge of the source, less than 0 inside, up to `reach`.
// Exact by the edge and by the ends of the outline, `ends.x` outside and
// `ends.y` inside; to less than a pixel elsewhere, where only light changes slowly.
fn distance_at(p: vec2f, reach: f32, ends: vec2f, soft: f32) -> f32 {
  let near = vec2i(floor(p + 0.5));
  let side = select(1.0, -1.0, alpha(near) >= 0.5);
  let half = vec2i(floor(vec2f(near) * 0.5));
  let other = select(vec2i(-1), vec2i(1), (near & vec2i(1)) == vec2i(1));
  let last = vec2i(picture_size()) - 1;
  // Each block knows one pixel of the edge: the two nearest of the four around.
  let none = reach + 3.0;
  var first = vec2i(0);
  var second = vec2i(0);
  var nearest = none;
  var next = none;
  for (var i = 0; i < 4; i++) {
    let h = clamp(half + vec2i(i % 2, i / 2) * other, vec2i(0), last);
    let c = pixel(h);
    let kept = round(c.rg / c.a * 255.0) - 128.0;
    if (kept.x < -127.5) { continue; }
    let q = h * 2 + vec2i(kept);
    let far = length(vec2f(q) - p);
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
  if (nearest >= none) { return side * 200.0; }
  let end = select(ends.y, ends.x, side > 0.0);
  let exact = nearest < 5.0 || (nearest > end * (1.0 - soft) - 4.0 && nearest < end + 4.0);
  let found = followed(p, first, second, next < none, select(1, 9, exact));
  // Just by the edge its own side is known better than from the pixel.
  if (abs(found.away) < 1.0) { return found.away; }
  return side * abs(found.away);
}

// The two blurred shapes at `p`.
fn blurred(p: vec2f) -> vec2f {
  let at = (p + 0.5) * 0.5 - 0.5;
  let first = vec2i(floor(at));
  let part = at - floor(at);
  let last = vec2i(picture_size()) - 1;
  var sum = vec2f(0.0);
  for (var i = 0; i < 4; i++) {
    let step = vec2i(i % 2, i / 2);
    let w = mix(1.0 - part, part, vec2f(step));
    let c = pixel(clamp(first + step, vec2i(0), last));
    sum += w.x * w.y * vec2f(c.b / c.a, (c.a * 255.0 - 1.0) / 254.0);
  }
  return sum;
}

// How much of a line `thick` wide there is at `x` from where it starts.
fn band(x: f32, thick: f32, soft: f32) -> f32 {
  if (thick <= 0.0) { return 0.0; }
  let c = clamp((thick + 0.5 - x) / (1.0 + soft * thick), 0.0, 1.0);
  return mix(c, c * c * (3.0 - 2.0 * c), soft);
}

fn over(top: vec4f, under: vec4f) -> vec4f { return top + under * (1.0 - top.a); }

// Straight color, on what is there and no further.
fn atop(color: vec4f, much: f32, under: vec4f) -> vec4f {
  return vec4f(mix(under.rgb, color.rgb * under.a, color.a * much), under.a);
}

fn hue(turn: f32) -> vec3f {
  let away = abs(fract(turn + vec3f(0.0, 0.6666667, 0.3333333)) * 6.0 - 3.0);
  return clamp(away - 1.0, vec3f(0.0), vec3f(1.0));
}

// The color of the lines at `uv`; `one` when there is a single color.
fn paint(uv: vec2f, one: vec4f, phase: f32) -> vec4f {
  let kind = param(3u).x;
  if (kind == 0.0) { return one; }
  let box = max(full * (1.0 - 2.0 * edge()), vec2f(1.0));
  let turn = param(6u).x / 360.0 + select(0.0, phase, kind == 1.0);
  let way = vec2f(cos(turn * TURN), sin(turn * TURN));
  let t = dot((uv - 0.5) * full, way) / dot(box, abs(way)) + 0.5;
  if (kind == 1.0) { return mix(param(4u), param(5u), clamp(t, 0.0, 1.0)); }
  return vec4f(hue(t - phase), param(4u).a);
}

fn effect(uv: vec2f) -> vec4f {
  full = size();
  let source = original(uv);
  let p = floor(uv * size());
  let place = param(0u).x;
  let thick = param(1u).x;
  let soft = param(2u).x * 0.01;
  let glow = param(7u).x;
  let out = thick * select(select(0.5, 0.0, place == 1.0), 1.0, place == 0.0);
  let into = thick - out;
  let neon = glow == 4.0;
  let tight = min(0.6 * param(8u).x, 124.0 - thick);
  let reach = thick + select(0.0, tight, neon) + 1.0;
  // The shadow is the shape moved. A sharp one is measured as the outline is.
  let dark = param(13u);
  let fall = param(11u).x / 360.0 * TURN;
  let spot = p - param(10u).x * vec2f(cos(fall), sin(fall));
  let blur = param(12u).x * 0.5;
  let sharp = dark.a > 0.0 && blur < 1.0 && out > 0.0;
  var s = 0.0;
  var far = 200.0;
  for (var i = 0; i < 2; i++) {
    let d = distance_at(select(p, spot, i == 1), reach, vec2f(out, into), soft);
    if (i == 0) { s = d; } else { far = d; }
    if (!sharp) { break; }
  }

  let phase = fract(time() * param(15u).x / 60.0);
  var beat = 1.0;
  if (param(3u).x == 0.0) { beat = 0.6 + 0.4 * cos(phase * TURN); }

  // What is under the source stops just inside its edge: it does not show
  // through a source one can see through.
  let outside = clamp(s + 2.0, 0.0, 1.0);
  // The light and the shadow end softly where the room does.
  let margin = edge() * size();
  let rest = min(p + 0.5, size() - p - 0.5);
  let ends = smoothstep(vec2f(0.0), clamp(margin * 0.5, vec2f(0.001), vec2f(16.0)), rest);
  let room = ends.x * ends.y;

  var under = vec4f(0.0);
  if (dark.a > 0.0) {
    var shade = blurred(spot).y;
    if (blur < 1.0) {
      var clear = original((spot + 0.5) / size()).a;
      let there = (spot + 0.5) / size();
      if (any(there < vec2f(0.0)) || any(there > vec2f(1.0))) { clear = 0.0; }
      shade = mix(max(clear, band(far, out, soft) * param(4u).a), shade, blur);
    }
    let much = dark.a * shade * room;
    under = vec4f(dark.rgb * much, much);
  }

  var light = vec2f(0.0);
  if (glow > 0.0) {
    let wide = max(param(8u).x / 2.5, 0.5);
    let shape = blurred(p).x;
    // What the blur leaves at the edge itself: a half for one shape, less for
    // the two sides of a line.
    let across = select(0.5, 0.25 + 0.5 / (1.0 + exp(1.7 * thick / wide)), glow > 2.0);
    light = clamp(vec2f(shape, 1.0 - shape) / across, vec2f(0.0), vec2f(1.0));
    if (neon) {
      let far = vec2f(s - out, -s - into);
      let close = clamp(1.0 - max(far, vec2f(0.0)) / max(tight, 1.0), vec2f(0.0), vec2f(1.0));
      light = 1.0 - (1.0 - 0.6 * light) * (1.0 - 0.8 * close * close * close);
    }
    light *= vec2f(select(1.0, 0.0, glow == 2.0), select(1.0, 0.0, glow == 1.0));
    light *= beat;
  }
  let halo = paint(uv, param(9u), phase);
  let shine = halo.a * light.x * outside * room;
  under = over(vec4f(halo.rgb * shine, shine), under);

  var line = paint(uv, param(4u), phase);
  if (neon && thick > 0.0) {
    // Nearly white in the middle, its own color on both sides.
    let middle = abs(s - 0.5 * (out - into)) / (0.5 * thick);
    line = vec4f(mix(line.rgb, vec3f(1.0), 0.85 * (1.0 - smoothstep(0.2, 1.0, middle))), line.a);
  }
  line.a *= mix(1.0, beat, 0.5);
  let outer = line.a * band(s, out, soft) * outside;
  under = over(vec4f(line.rgb * outer, outer), under);

  var top = atop(halo, light.y, source);
  top = atop(line, band(-s, into, soft), top);
  return over(top, under);
}
