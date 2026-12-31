// Pass 11, at full size: the colors. The shadow, the glow, the outline and the
// source, put together.
//
// param: 0 place of the outline, 1 thickness, 2 softness, 3 paint, 4 color,
// 5 second color, 6 angle, 7 glow, 8 its size, 9 its color, 10 distance of the
// shadow, 11 its direction, 12 its blur, 13 its color, 14 room, 15 speed.

const TURN = 6.2831853;

fn over(top: vec4f, under: vec4f) -> vec4f { return top + under * (1.0 - top.a); }

// Straight color, on what is there and no further.
fn atop(color: vec4f, much: f32, under: vec4f) -> vec4f {
  return vec4f(mix(under.rgb, color.rgb * under.a, color.a * much), under.a);
}

fn effect(uv: vec2f) -> vec4f {
  let full = size();
  let p = floor(uv * full);
  let source = original_pixel(vec2i(p));
  let made = pixel(vec2i(p));
  let kept = made.rgb / made.a;
  let much = kept.r;
  let packed = round(kept.g * 255.0);
  let outside = packed >= 128.0;
  let middle = (packed - select(0.0, 128.0, outside)) / 127.0;
  let place = param(0u).x;
  let thick = param(1u).x;
  let kind = param(3u).x;
  let glow = param(7u).x;
  let dark = param(13u);

  // One color for each part, or the color at this place for both.
  var line = param(4u);
  var halo = param(9u);
  let phase = fract(time() * param(15u).x / 60.0);
  var beat = 1.0;
  if (kind == 0.0) {
    beat = 0.6 + 0.4 * cos(phase * TURN);
  } else {
    let box = max(full * (1.0 - 2.0 * edge()), vec2f(1.0));
    let turn = (param(6u).x / 360.0 + select(0.0, phase, kind == 1.0)) * TURN;
    let way = vec2f(cos(turn), sin(turn));
    let t = dot((uv - 0.5) * full, way) / dot(box, abs(way)) + 0.5;
    if (kind == 1.0) {
      line = mix(line, param(5u), clamp(t, 0.0, 1.0));
    } else {
      let away = abs(fract(t - phase + vec3f(0.0, 0.6666667, 0.3333333)) * 6.0 - 3.0);
      line = vec4f(clamp(away - 1.0, vec3f(0.0), vec3f(1.0)), line.a);
    }
    halo = line;
  }
  // The middle of the neon is nearly white.
  line = vec4f(mix(line.rgb, vec3f(1.0), 0.85 * middle), line.a * mix(1.0, beat, 0.5));

  // The light and the shadow end softly where the room does.
  let rest = min(p + 0.5, full - p - 0.5);
  let ends = smoothstep(vec2f(0.0), clamp(edge() * full * 0.5, vec2f(0.001), vec2f(16.0)), rest);
  let room = ends.x * ends.y;

  // What is under the source stops just inside its edge: it does not show through
  // a source one can see through. The shadow does.
  var fallen = (made.a - 0.25) / 0.75;
  let blur = param(12u).x * 0.25;
  if (dark.a > 0.0 && blur < 1.0) {
    // A shadow with little blur is the shape itself, moved: the source and its
    // outline, where the shadow comes from.
    let fall = param(11u).x * 0.017453293;
    let spot = vec2i(p) - vec2i(round(param(10u).x * vec2f(cos(fall), sin(fall))));
    var clear = 0.0;
    if (all(spot >= vec2i(0)) && all(spot < vec2i(full))) {
      let there = pixel(spot);
      clear = original_pixel(spot).a;
      if (thick > 0.0 && place != 1.0) {
        clear = max(clear, param(4u).a * select(there.r / there.a, 1.0, clear >= 0.5));
      }
    }
    fallen = mix(clear, fallen, blur);
  }
  let shade = dark.a * clamp(fallen, 0.0, 1.0) * room;
  var under = vec4f(dark.rgb * shade, shade);
  var top = source;
  if (glow > 0.0) {
    let light = kept.b * beat;
    if (outside && glow != 2.0) {
      let shine = halo.a * light * room;
      under = over(vec4f(halo.rgb * shine, shine), under);
    }
    if (glow > 1.0) { top = atop(halo, light, top); }
  }
  if (thick > 0.0) {
    if (outside && place != 1.0) { under = over(vec4f(line.rgb, 1.0) * line.a * much, under); }
    if (place != 0.0) { top = atop(line, much, top); }
  }
  return over(top, under);
}
