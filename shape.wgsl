// Pass 7, at a quarter of the size: the shapes to blur. The offset to the nearest
// edge goes on in the first two bytes; the third is what glows, the fourth what
// casts the shadow, from a quarter up so that the pixel is never empty.

fn alpha(q: vec2i, full: vec2i) -> f32 {
  return select(0.0, original_pixel(q).a, all(q >= vec2i(0)) && all(q < full));
}

fn effect(uv: vec2f) -> vec4f {
  let full = vec2i(original_size());
  let at = vec2i(uv * size());
  // The mean alpha of the block.
  let texel = 1.0 / vec2f(full);
  let middle = vec2f(at * 4 + 2) * texel;
  let a = 0.25 * (original(middle - texel).a + original(middle + texel).a
    + original(middle + texel * vec2f(1.0, -1.0)).a + original(middle + texel * vec2f(-1.0, 1.0)).a);

  let thick = param(1u).x;
  let glow = param(7u).x;
  let c = pixel(at);
  var offset = vec2f(-128.0);
  // How far the edge is, less than 0 inside.
  var s = select(200.0, -200.0, a >= 0.5);
  if (c.a > 0.0) {
    offset = round(c.rg * 255.0) - 128.0;
    let q = at * 4 + vec2i(offset);
    let v = vec2f(1.5) - offset;
    var slope = vec2f(0.0);
    var around = 0.0;
    for (var i = 0; i < 9; i++) {
      let step = vec2i(i % 3, i / 3) - 1;
      let much = alpha(q + step, full);
      slope -= vec2f(step) * much;
      around += much;
    }
    let n = slope / max(length(slope), 0.001);
    // The edge is where the pixels around are half covered.
    let away = dot(v, n) - clamp((around - 4.5) / 3.0, -0.5, 1.0);
    let far = length(v);
    s = select(far, -far, a >= 0.5);
    if (far < 6.0 || abs(away) > 0.8 * far) { s = away; }
  }

  let place = param(0u).x;
  let out = thick * select(select(0.5, 0.0, place == 1.0), 1.0, place == 0.0);
  let into = thick - out;
  let whole = clamp((out + 2.0 - s) * 0.25, 0.0, 1.0);
  let heart = clamp((2.0 - into - s) * 0.25, 0.0, 1.0);
  var light = 0.5 * (whole + heart);
  if (glow == 1.0) { light = whole; }
  if (glow == 2.0) { light = heart; }
  var shade = a;
  if (out > 0.0) {
    let soft = param(2u).x * 0.01;
    let line = clamp((out + 2.0 - s) / (4.0 + soft * out), 0.0, 1.0);
    shade = max(a, line * param(4u).a);
  }
  let w = 0.25 + 0.75 * shade;
  return vec4f(vec3f((offset + 128.0) / 255.0, light) * w, w);
}
