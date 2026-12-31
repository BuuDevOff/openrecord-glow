// Pass 8, at half the size: the shapes to blur. The offset to the nearest edge
// goes on in the first two bytes, for the last pass; the third is what glows, the
// fourth what casts the shadow, from 1 so that the pixel is never empty.

fn band(x: f32, thick: f32, soft: f32) -> f32 {
  let c = clamp((thick + 1.0 - x) / (2.0 + soft * thick), 0.0, 1.0);
  return select(0.0, mix(c, c * c * (3.0 - 2.0 * c), soft), thick > 0.0);
}

fn effect(uv: vec2f) -> vec4f {
  let at = vec2i(uv * size());
  let c = pixel(at);
  var offset = vec2f(-128.0);
  var far = 200.0;
  var side = 0.0;
  if (c.a > 0.0) {
    let kept = round(c.rgb / c.a * 255.0) - 128.0;
    offset = kept.xy;
    let turn = (c.a * 255.0 - 1.0) / 254.0 * 6.2831853;
    let n = vec2f(cos(turn), sin(turn));
    let away = vec2f(0.5) - offset - n * kept.z * 0.01;
    far = length(away);
    side = dot(away, n);
  }
  let a = original(vec2f(at * 2 + 1) / original_size()).a;
  var s = select(1.0, -1.0, a >= 0.5) * far;
  if (far < 2.0) { s = side; }

  let place = param(0u).x;
  let thick = param(1u).x;
  let out = thick * select(select(0.5, 0.0, place == 1.0), 1.0, place == 0.0);
  let into = thick - out;
  let whole = clamp((out + 1.0 - s) * 0.5, 0.0, 1.0);
  let heart = clamp((1.0 - into - s) * 0.5, 0.0, 1.0);
  let glow = param(7u).x;
  var light = 0.5 * (whole + heart);
  if (glow == 1.0) { light = whole; }
  if (glow == 2.0) { light = heart; }
  let line = param(4u).a;
  let shade = max(a, band(s, out, param(2u).x * 0.01) * line);
  let w = (1.0 + round(shade * 254.0)) / 255.0;
  return vec4f(vec3f((offset + 128.0) / 255.0, light) * w, w);
}
