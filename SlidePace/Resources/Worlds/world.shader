// The living worlds: one picture, its depth, and what moves in it.
// Written once for Metal (the app) and WebGL (tools/worlds/preview.html); each adds its own few lines on top.
//
// img  the picture                       noi  smooth random numbers (256 x 256, repeats)
// m1   r depth (1 = near)  g what flows  b what glows (with flames: 0.5 nothing, darker small lights, brighter fire and what it lights)
// m2   rg direction of flow (0.5 = still)  b what sways in the wind
// spr  a wheel (the sails of a mill): its colours on the left half, how solid it is on the right half

struct U {
    vec2 size;      // pixels on screen
    vec2 image;     // pixels in the picture
    vec2 focus;     // the point that must stay visible when the picture is cropped
    vec2 drift;     // where the camera is now
    float time;
    float zoom;
    float pivot;    // the depth that does not move with the camera
    float growth;   // how awake the world is, 0...1
    float beat, beatGain;   // seconds since something good happened, and how good
    float flowSpeed, flowPeriod;
    float ripple, rippleSize, horizon, glitter;
    float sway, cloth;      // leaves in the wind, curtains
    float twinkle, twinkleGrid, twinkleSpeed, glowWave, glowGain;
    float flame;    // fires and candles flicker
    float aurora;
    float stars, starScale, starSky;
    float curtain, curtainY;   // northern lights painted onto a dark sky
    float fog, fogScale, fogSpeed, fogNear, fogFar, fogLow, fogHigh;
    vec3 fogColor;
    float rays, raysReach, raysSpeed;
    vec2 raysFrom;
    vec3 raysColor;
    float flash, bolt;      // far lightning; what the glow map marks strikes with it (above 0: drawn in raysColor, below 0: lit up)
    float glass;    // rain running down a window
    float breathe;  // something alive in the middle of the picture
    vec2 breatheAt;
    float breatheSize;
    float bob;      // a ship rising and falling on the sea
    float wheel;    // how fast the sails of the mills turn
    vec3 wheelA, wheelB, wheelC;   // where each stands and how far it reaches (in heights of the picture)
    float pixels;   // drawn as this many squares across
    float exposure, contrast, saturation, warmth, vignette, shade;
    float soft;     // out of focus
    // particles
    float kind, count, partSize, partSpeed, wind, partGlow;
    vec3 partColor;
    vec3 partColor2;
    vec2 partFrom;    // embers can rise from one fire (0 = from everywhere)
    float partSpread;
};

const float PI = 3.14159265;

// smoothstep that may also run backwards
float sstep(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }

float hash1(float n) { return fract(sin(n * 127.1 + 3.7) * 43758.5453); }

vec4 noise4(vec2 p T_ARGS) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return TEXL(noi, (i + f + 0.5) / 256.0, 0.0);
}
float noise1(vec2 p T_ARGS) { return noise4(p T_PASS).x; }
float fbm(vec2 p T_ARGS) {
    float s = 0.0, a = 0.5;
    for (int k = 0; k < 4; k++) { s += a * noise1(p T_PASS); p = vec2(1.6 * p.x + 1.2 * p.y, -1.2 * p.x + 1.6 * p.y) + 17.3; a *= 0.5; }
    return s / 0.9375;
}

// Fills the screen with the picture, keeping the focus point in view.
vec2 cover(vec2 p, constant_ U_ u) {
    float sa = u.size.x / u.size.y, ia = u.image.x / u.image.y;
    vec2 k = sa > ia ? vec2(1.0, ia / sa) : vec2(sa / ia, 1.0);
    k /= u.zoom;
    vec2 c = clamp(u.focus, k * 0.5 + 0.004, 1.0 - k * 0.5 - 0.004);
    return c + (p - 0.5) * k;
}

// Looks up the picture where the moving camera sees it: near things slide more than far ones.
vec2 parallax(vec2 uv T_ARGS) {
    vec2 q = uv;
    for (int k = 0; k < 4; k++) q = uv - (TEXL(m1, q, 0.0).x - u.pivot) * u.drift;
    return q;
}

// Drops on a window: they gather, run down and leave a trail. xy = how light bends, z = how clear the glass is.
vec3 dropLayer(vec2 uv, float t T_ARGS) {
    vec2 grid = vec2(12.0, 2.0);
    uv.y -= t * 0.55;
    vec2 id = floor(uv * grid);
    float col = hash1(id.x * 1.37 + 11.0);
    uv.y += col;
    id = floor(uv * grid);
    vec4 n = noise4(id * 7.13 + 0.5 T_PASS);
    vec2 st = fract(uv * grid) - vec2(0.5, 0.0);
    float x = n.x - 0.5;
    float wig = sin(uv.y * 20.0 + sin(uv.y * 20.0));
    x = (x + wig * (0.5 - abs(x)) * (n.z - 0.5)) * 0.7;
    float ti = fract(t * (0.5 + n.w * 0.5) + n.y);
    float y = (sstep(0.0, 0.85, ti) * sstep(1.0, 0.85, ti) - 0.5) * 0.9 + 0.5;
    float d = length((st - vec2(x, y)) * vec2(1.0, grid.x / grid.y));
    float drop = sstep(0.36, 0.0, d);
    float r = sqrt(sstep(1.0, y, st.y));
    float cd = abs(st.x - x);
    float trail = sstep(0.23 * r, 0.15 * r * r, cd) * sstep(-0.02, 0.02, st.y - y);
    trail *= r * r;
    float bead = sstep(0.23 * r, 0.0, cd) * max(0.0, (sin(st.y * grid.x * PI * 2.2) * 0.5 + 0.5) - st.y) * sstep(-0.02, 0.02, st.y - y) * n.z;
    float m = drop + bead * 0.8 * r;
    return vec3(m, trail, m);
}
float stillDrops(vec2 uv, float t T_ARGS) {
    uv *= 34.0;
    vec2 id = floor(uv), st = fract(uv) - 0.5;
    vec4 n = noise4(id * 3.77 + 0.5 T_PASS);
    vec2 p = (n.xy - 0.5) * 0.7;
    float fade = sstep(0.0, 0.05, fract(t * 0.6 + n.z)) * sstep(1.0, 0.5, fract(t * 0.6 + n.z));
    return sstep(0.32, 0.0, length(st - p)) * fract(n.w * 10.0) * fade;
}
float drops(vec2 uv, float t T_ARGS) {
    float s = stillDrops(uv, t T_PASS);
    vec3 a = dropLayer(uv, t T_PASS), b = dropLayer(uv * 1.87 + 3.1, t * 1.1 T_PASS);
    float c = s + a.x + b.x;
    return sstep(0.3, 1.0, c);
}

// Stars that are sharp at any size, each with its own colour and its own flicker.
vec3 starLayer(vec2 q, float t, float few T_ARGS) {
    vec2 id = floor(q), st = fract(q) - 0.5;
    vec4 n = TEXL(noi, (id + 0.5) / 256.0, 0.0), m = TEXL(noi, (id.yx + 77.5) / 256.0, 0.0);
    float on = step(few, m.x);
    vec2 d = st - (n.xy - 0.5) * 0.72;
    float mag = pow(n.z, 5.0), size = mix(0.030, 0.085, mag);
    float r = length(d);
    float g = exp(-r * r / (size * size)) * mix(0.28, 1.25, mag) + 0.10 * mag * exp(-r * 11.0);
    float tw = 0.72 + 0.28 * sin(t * (0.9 + 2.6 * m.y) + m.z * 60.0) * sin(t * 0.61 + n.w * 40.0);
    return mix(vec3(1.0, 0.86, 0.70), vec3(0.72, 0.85, 1.0), m.w) * g * on * tw;
}

// Curtains of the northern lights: a wandering lower edge with tall rays above it.
vec3 curtains(vec2 q, float t T_ARGS) {
    vec3 sum = vec3(0.0);
    for (int k = 0; k < 3; k++) {
        float f = float(k), sx = q.x * (0.95 + 0.4 * f) + f * 7.7 + t * 0.004 * (f - 1.0);
        float base = u.curtainY - 0.07 * f + 0.34 * (noise1(vec2(sx * 1.25 + t * 0.021, t * 0.027 + f * 5.0) T_PASS) - 0.5) + 0.07 * (noise1(vec2(sx * 4.3 - t * 0.05, t * 0.05 + f) T_PASS) - 0.5);
        float h = base - q.y;
        float ray = noise1(vec2(sx * 23.0 + 1.2 * h, t * 0.20 + f * 3.0) T_PASS) * 0.6 + noise1(vec2(sx * 58.0, t * 0.33 + f) T_PASS) * 0.4;
        float up = max(h, 0.0);
        float soft = 0.030 + 0.075 * noise1(vec2(sx * 2.9 + 40.0, t * 0.04) T_PASS);
        float body = sstep(-soft, soft * 0.8, h) * (0.85 * exp(-up / (0.045 + 0.09 * ray)) + 0.75 * exp(-up / (0.15 + 0.26 * ray)));
        float some = sstep(0.34, 0.80, noise1(vec2(sx * 1.7 + 3.0, t * 0.045 + f * 2.0) T_PASS));
        vec3 c = mix(vec3(0.22, 1.0, 0.60), vec3(0.52, 0.30, 1.0), sstep(0.03, 0.30, h));
        sum += c * body * (0.12 + 1.35 * ray * ray + 0.25 * ray) * some * (1.0 - 0.22 * f);
    }
    return sum;
}

vec3 grade(vec3 c, vec2 p, constant_ U_ u) {
    float awake = mix(0.72, 1.0, u.growth);
    c *= u.exposure * mix(0.8, 1.0, awake);
    c = (c - 0.5) * u.contrast + 0.5;
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    c = mix(vec3(l), c, u.saturation * mix(0.62, 1.0, awake));
    c += vec3(0.05, 0.012, -0.045) * u.warmth * (0.35 + l);
    vec2 v = (p - vec2(0.5, 0.48)) * vec2(1.0, 0.92);
    c *= 1.0 - u.vignette * sstep(0.12, 0.62, dot(v, v) * 1.6);
    return clamp(c, 0.0, 1.0) * u.shade;
}

vec4 sails(vec2 uv, vec3 w, float turn T_ARGS) {
    if (w.z <= 0.0) return vec4(0.0);
    vec2 d = (uv - w.xy) * vec2(u.image.x / u.image.y, 1.0) / w.z;
    if (dot(d, d) >= 1.0) return vec4(0.0);
    float c = cos(turn), s = sin(turn), far = max(0.0, log2(u.wheelA.z / w.z));
    vec2 q = vec2(c * d.x + s * d.y, c * d.y - s * d.x) * 0.5 + 0.5;
    vec2 e = vec2(clamp(q.x, 0.01, 0.99) * 0.5, q.y);
    return vec4(mix(TEXL(spr, e, far).xyz, vec3(0.62, 0.74, 0.84), min(0.30, far * 0.10)), TEXL(spr, e + vec2(0.5, 0.0), far).x);
}

vec3 worldColor(vec2 p T_ARGS) {
    float t = u.time;
    float asp = u.image.x / u.image.y;
    if (u.pixels > 0.5) { vec2 n = vec2(u.pixels, floor(u.pixels * u.size.y / u.size.x)); p = (floor(p * n) + 0.5) / n; }

    float blur = u.soft;
    vec2 bend = vec2(0.0);
    if (u.glass > 0.0) {
        vec2 g = p * vec2(u.size.x / u.size.y, 1.0) * 1.15;
        float c0 = drops(g, t * 0.34 T_PASS);
        float cx = drops(g + vec2(0.0016, 0.0), t * 0.34 T_PASS), cy = drops(g + vec2(0.0, 0.0016), t * 0.34 T_PASS);
        bend = vec2(c0 - cx, c0 - cy) * 0.55 * u.glass;
        vec3 a = dropLayer(g, t * 0.34 T_PASS), b = dropLayer(g * 1.87 + 3.1, t * 0.374 T_PASS);
        blur = mix(4.4, 0.6, clamp(max(a.y, b.y) * 0.9 + c0, 0.0, 1.0)) * u.glass;
    }

    vec2 uv = parallax(cover(p + bend, u) T_PASS);
    vec3 a = TEXL(m1, uv, 0.0).xyz;
    vec3 b = TEXL(m2, uv, 0.0).xyz;
    float depth = a.x, moving = a.y;
    float glow = a.z, lamp = 0.0;
    if (u.flame > 0.0) { glow = max(0.0, 0.98 - a.z * 2.0); lamp = max(0.0, a.z * 2.0 - 1.02); }
    vec2 dir = (b.xy - 0.5) * 2.0;

    // wind in the leaves
    if (u.sway > 0.0) {
        float gust = 0.55 + 0.9 * noise1(vec2(uv.x * 1.7 - t * 0.21, t * 0.09) T_PASS);
        vec2 w = noise4(vec2(uv.x * asp * 9.0 - t * 0.55, uv.y * 9.0 + t * 0.17) T_PASS).xy - 0.5;
        vec2 w2 = noise4(vec2(uv.x * asp * 31.0 - t * 1.6, uv.y * 31.0) T_PASS).zw - 0.5;
        uv += (w * vec2(1.0, 0.45) + w2 * 0.28) * gust * u.sway * b.z * vec2(1.0, asp) * 0.01;
    }

    if (u.cloth > 0.0) {
        vec2 w = vec2(0.6 * sin(t * 1.05 + uv.y * 8.0 - uv.x * 5.0) + 0.4 * sin(t * 0.63 + uv.y * 4.0 + uv.x * 3.0), 0.4 * sin(t * 0.8 + uv.x * 11.0 + uv.y * 3.0));
        uv += w * (0.7 + 0.6 * sin(t * 0.23)) * u.cloth * b.z * 0.011;
    }

    // the flame itself dances
    if (lamp > 0.55) {
        vec2 w = noise4(vec2(uv.x * asp * 26.0 + 3.0, uv.y * 34.0 + t * 3.1) T_PASS).xy - 0.5;
        uv.x += w.x * sstep(0.55, 0.95, lamp) * u.flame * 0.0042;
        uv.y += w.y * sstep(0.55, 0.95, lamp) * u.flame * 0.0030;
    }

    // a slow pulse, like a jellyfish swimming
    if (u.breathe > 0.0) {
        vec2 d = (uv - u.breatheAt) * vec2(asp, 1.0);
        float k = exp(-dot(d, d) / (u.breatheSize * u.breatheSize));
        float s = sin(t * 1.15), s2 = sin(t * 1.15 - 1.1);
        uv -= vec2(sin(t * 0.21) * 0.012, sin(t * 0.33) * 0.016 + 0.006 * s2) * k * u.breathe;
        uv -= d / vec2(asp, 1.0) * vec2(0.085 * s, -0.05 * s) * k * u.breathe;
        uv.x -= sin(d.y * 55.0 - t * 2.4) * 0.0016 * k * sstep(0.0, 0.05, d.y) * u.breathe;
    }

    if (u.bob > 0.0) {
        vec2 d = (uv - u.breatheAt) * vec2(asp, 1.0) / vec2(u.breatheSize * 1.35, u.breatheSize);
        float k = exp(-pow(dot(d, d), 2.0)) * u.bob, a1 = sin(t * 0.62) * 0.016 * k;
        uv.y -= (sin(t * 0.62 + 1.2) * 0.0052) * k;
        uv += vec2(-(uv.y - u.breatheAt.y - 0.06) / asp, (uv.x - u.breatheAt.x) * asp) * a1;
    }

    // light bent by moving water
    vec2 rip = vec2(0.0);
    float water = 0.0, spark = 0.0;
    if (u.ripple > 0.0) {
        float z = clamp((uv.y - u.horizon) / max(0.001, 1.0 - u.horizon), 0.0, 1.0);
        float far = 1.0 / (z * 1.5 + 0.09);
        vec2 q = vec2((uv.x - 0.5) * asp * far, far * 1.4) * u.rippleSize;
        vec4 n = noise4(q * 3.1 + vec2(t * 0.35, t * 0.62) T_PASS), m = noise4(q * 7.7 + vec2(-t * 0.5, t * 0.9) T_PASS);
        rip = (n.xy + m.zw * 0.6 - 0.8);
        water = moving * sstep(u.horizon, u.horizon + 0.012, uv.y);
        uv += rip * vec2(0.6, 1.0) * u.ripple * water * mix(0.25, 1.0, z) * 0.01;
        vec2 e = vec2((uv.x - 0.5) * asp * mix(130.0, 46.0, sqrt(z)), 150.0 * z / (z + 0.35)) * u.rippleSize;
        spark = noise1(e + vec2(t * 1.1, t * 0.5) T_PASS) * noise1(e * vec2(1.7, 1.4) - vec2(t * 1.4, t * 0.6) + 9.0 T_PASS) * (0.55 + 0.9 * n.z);
    }

    vec3 col;
    if (moving > 0.004 && u.flowSpeed > 0.0) {
        float ph = t / u.flowPeriod + noise1(uv * vec2(asp, 1.0) * 4.0 T_PASS) * 0.8;
        float f0 = fract(ph), f1 = fract(ph + 0.5);
        vec2 go = dir * u.flowSpeed * u.flowPeriod * moving;
        vec2 curl = (noise4(uv * vec2(asp, 1.0) * 6.0 + t * 0.03 T_PASS).xy - 0.5) * 0.25 * length(go);
        vec3 c0 = TEXL(img, uv - (go + curl) * (f0 - 0.5), blur).xyz;
        vec3 c1 = TEXL(img, uv - (go - curl) * (f1 - 0.5), blur).xyz;
        col = mix(c0, c1, abs(1.0 - 2.0 * f0));
    } else {
        col = TEXL(img, uv, blur).xyz;
    }
    if (u.wheel > 0.0) {
        vec4 a1 = sails(uv, u.wheelA, t * u.wheel T_PASS), a2 = sails(uv, u.wheelB, t * u.wheel * 1.25 + 0.5 T_PASS), a3 = sails(uv, u.wheelC, t * u.wheel * 1.1 + 1.1 T_PASS);
        col = mix(mix(mix(col, a3.xyz, a3.w), a2.xyz, a2.w), a1.xyz, a1.w);
    }
    vec3 still = col;

    // sun on the water
    if (u.glitter > 0.0) {
        float s = sstep(0.40, 0.74, spark);
        col += still * (0.4 + 2.2 * dot(still, vec3(0.333))) * s * u.glitter * water;
    }

    // curtains of the northern lights
    if (u.aurora > 0.0) {
        float cur = noise1(vec2(uv.x * 6.0 + noise1(vec2(uv.y * 3.0, t * 0.07) T_PASS) * 1.6 - t * 0.10, t * 0.11) T_PASS);
        float st = noise1(vec2(uv.x * 46.0 + uv.y * 9.0 - t * 0.42, t * 0.16) T_PASS);
        float g = clamp((col.y - max(col.x, col.z) * 0.72) * 3.2, 0.0, 1.0) * sstep(0.35, 0.0, depth);
        col *= 1.0 + u.aurora * g * ((cur - 0.42) * 2.1 + (st - 0.5) * 0.75);
        col += vec3(0.02, 0.10, 0.07) * u.aurora * g * sstep(0.55, 0.9, cur);
    }

    if (u.stars > 0.0) {
        float sky = sstep(u.starSky, 0.0, depth);
        vec2 q = uv * vec2(asp, 1.0) * u.starScale;
        col += (starLayer(q, t, 0.45 T_PASS) + 0.8 * starLayer(q * 2.1 + 31.0, t, 0.30 T_PASS)) * u.stars * sky * clamp(1.15 - 1.4 * dot(still, vec3(0.33)), 0.0, 1.0);
    }

    if (u.curtain > 0.0) {
        float sky = sstep(0.075, 0.0, depth);
        col += curtains(vec2(uv.x * asp, uv.y), t T_PASS) * u.curtain * sky * 0.62;
    }

    // windows and lamps
    if (u.twinkle > 0.0) {
        vec2 g = uv * vec2(asp, 1.0) * u.twinkleGrid;
        float tw;
        if (u.twinkleGrid > 12.0) {
            vec4 n = noise4(g T_PASS);
            tw = noise1(vec2(n.x * 23.0, t * (0.7 + 1.4 * n.y) * u.twinkleSpeed + n.z * 11.0) T_PASS);
        } else {
            tw = 0.55 * noise1(g + vec2(t * 0.31, t * 0.83) * u.twinkleSpeed T_PASS) + 0.45 * noise1(vec2(t * 2.3 * u.twinkleSpeed, uv.x * asp * 1.2) T_PASS);
        }
        col += still * glow * clamp((tw - 0.42) * 2.0 * u.twinkle, -0.55, 1.6);
    }
    if (lamp > 0.0) {
        float f = noise1(vec2(t * 4.6, uv.x * asp * 1.7 + uv.y * 2.3) T_PASS) * 0.62 + noise1(vec2(t * 11.0 + 5.0, uv.x * asp * 1.7) T_PASS) * 0.38;
        col += still * lamp * (f - 0.46) * 1.15 * u.flame;
        col += vec3(1.0, 0.60, 0.24) * lamp * lamp * (f - 0.30) * 0.10 * u.flame;
    }
    if (u.glowGain > 0.0) {
        float wv = 0.5 + 0.5 * sin(depth * 26.0 - t * u.glowWave);
        float gate = pow(wv, 3.0);
        col += still * glow * (gate * 1.8 - 0.35) * u.glowGain;
        col += u.raysColor * glow * gate * 0.35 * u.glowGain;
    }

    // light through the trees, the clouds or the water
    if (u.rays > 0.0) {
        vec2 d = (uv - u.raysFrom) * vec2(asp, 1.0);
        float r = length(d);
        vec2 dn = d / max(r, 0.001);
        float n = noise1(dn * 6.0 + vec2(t * u.raysSpeed, 4.0) T_PASS) * 0.46 + noise1(dn * 15.0 - vec2(t * u.raysSpeed * 1.7, 0.0) T_PASS) * 0.32 + noise1(dn * 39.0 + vec2(0.0, t * u.raysSpeed * 2.3) T_PASS) * 0.22;
        float ray = pow(sstep(0.26, 0.92, n), 1.6) * 1.35 * exp(-r / u.raysReach) * sstep(0.0, 0.22, r);
        ray *= mix(1.0, 0.35, sstep(0.55, 0.95, depth));
        col += u.raysColor * ray * u.rays * (0.8 + 0.2 * sin(t * 0.4));
    }

    // two sheets of mist at different distances
    if (u.fog > 0.0) {
        vec2 q = vec2(uv.x * asp, uv.y * 1.7) * u.fogScale;
        float w = t * u.fogSpeed;
        float f1 = fbm(q + vec2(w, 0.02 * w) + 0.6 * noise4(q * 0.7 - w * 0.4 T_PASS).xy T_PASS);
        float f2 = fbm(q * 1.9 + vec2(w * 1.8, 9.0) T_PASS);
        float band = sstep(u.fogLow - 0.22, u.fogLow, uv.y) * (1.0 - sstep(u.fogHigh, u.fogHigh + 0.22, uv.y));
        float away = 1.0 - depth;
        float d1 = sstep(u.fogNear, u.fogFar, away), d2 = sstep(u.fogNear * 0.45, u.fogFar * 0.7, away);
        float m = clamp(sstep(0.34, 0.78, f1) * d1 + sstep(0.42, 0.85, f2) * d2 * 0.45, 0.0, 1.0) * band;
        col = mix(col, u.fogColor, m * u.fog);
    }

    // lightning far away, soft and rare
    if (u.flash > 0.0) {
        float every = abs(u.bolt) > 0.0 ? 11.0 : 17.0;
        float k = floor(t / every), at = every * (0.24 + 0.52 * hash1(k)), s = t - k * every - at;
        float f = s > 0.0 ? exp(-s * 5.0) * (0.75 + 0.25 * sin(s * 31.0)) + (s > 0.55 ? 0.5 * exp(-(s - 0.55) * 4.0) : 0.0) : 0.0;
        vec2 d = uv - (abs(u.bolt) > 0.0 ? u.breatheAt : vec2(0.2 + 0.6 * hash1(k + 5.0), 0.12));
        col += vec3(0.62, 0.7, 0.86) * f * u.flash * exp(-dot(d, d) * 5.0) * sstep(0.25, 0.0, depth);
        if (u.bolt > 0.0) col = mix(col, u.raysColor * u.bolt, a.z * clamp(f * 2.2, 0.0, 1.0));
        else col *= 1.0 - u.bolt * a.z * clamp(f * 1.7, 0.0, 1.0);
    }

    // a wave of light when a slide or a session is done
    if (u.beat < 2.4) {
        float r = length((p - vec2(0.5, 0.45)) * vec2(u.size.x / u.size.y, 1.0));
        float w = (r - u.beat * 0.75) * 5.0;
        col += col * exp(-w * w) * sstep(2.4, 0.4, u.beat) * 0.55 * u.beatGain;
    }
    return grade(col, p, u);
}

// ---------------------------------------------------------------- what floats in the air
// kind: 1 snow 2 rain 3 petals 4 leaves 5 embers 6 fireflies 7 dust in the light 8 bubbles 9 blown sand 10 shooting stars
//       11 paper lanterns (every second one is the reflection of the one before) 12 birds or bats 13 smoke from partFrom, partGlow high

struct Part { vec2 at; vec2 axisX; vec2 axisY; float depth; float alpha; float seed; float turn; };

Part_ partAt(int i, constant_ U_ u) {
    Part_ o;
    float n = float(i);
    float h1 = hash1(n + 0.13), h2 = hash1(n * 1.7 + 5.2), h3 = hash1(n * 2.3 + 9.1), h4 = hash1(n * 3.1 + 2.7);
    float t = u.time * u.partSpeed;
    float asp = u.size.x / u.size.y;
    float z = pow(h3, 1.8);                       // most are far away
    float s = 0.0, a = 1.0, rot = 0.0, squash = 1.0, turn = 0.0;
    vec2 at = vec2(0.0);
    vec2 along = vec2(1.0, 0.0);
    int k = int(u.kind + 0.5);
    if (k == 1) {                                 // snow
        float v = mix(0.035, 0.15, z);
        at.y = fract(h2 + t * v) * 1.2 - 0.1;
        at.x = fract(h1 + u.wind * t * (0.4 + z) * 0.12 + sin(t * (0.3 + h4 * 0.5) + h1 * 30.0) * 0.012 * (1.0 + z * 2.0)) * 1.2 - 0.1;
        s = mix(0.0016, 0.0085, z * z) * u.partSize;
        a = mix(0.35, 0.95, h4) * mix(1.0, 0.55, z * z);
    } else if (k == 13) {                         // smoke and steam
        float up = fract(h2 + t * mix(0.030, 0.060, h4));
        vec2 lo = cover(vec2(0.0), u), hi = cover(vec2(1.0), u);
        vec2 q = u.partFrom + vec2((h1 - 0.5) * u.partSpread * (0.35 + up) + 0.07 * up * up * u.wind + 0.010 * up * sin(up * 7.0 + h3 * 20.0 + t * 0.4), -up * u.partGlow);
        at = (q - lo) / (hi - lo);
        s = mix(0.010, 0.050, up) * u.partSize * (0.7 + 0.6 * h3);
        rot = h1 * 6.28 + up * 2.0;
        z = 0.55;
        a = sstep(0.0, 0.18, up) * sstep(1.0, 0.30, up) * 0.20;
    } else if (k == 2) {                          // rain
        if (u.partGlow > 0.0) z *= u.partGlow;    // only far away: behind a window
        float v = mix(1.1, 2.3, z);
        at.y = fract(h2 + t * v * 0.62) * 1.4 - 0.2;
        at.x = fract(h1 + u.wind * (at.y * 0.12)) * 1.2 - 0.1;
        s = mix(0.0006, 0.0013, z) * u.partSize;
        along = normalize(vec2(u.wind * 0.12, 1.0));
        squash = mix(26.0, 46.0, z);
        a = mix(0.10, 0.34, z) * h4;
    } else if (k == 3 || k == 4) {                // petals and leaves
        float v = mix(0.030, 0.085, z) * (0.75 + 0.5 * h4);
        float fall = fract(h2 + t * v);
        at.y = fall * 1.25 - 0.12;
        float sw = sin(t * (0.55 + h4 * 0.5) + h1 * 40.0);
        at.x = fract(h1 + u.wind * t * mix(0.020, 0.055, z) + fall * 0.10 + sw * 0.022 * (0.5 + z)) * 1.24 - 0.12;
        s = mix(0.006, 0.024, z * z) * u.partSize * (0.8 + 0.4 * h1);
        rot = h1 * 6.28 + t * (0.35 + h2 * 0.8) * (h4 > 0.5 ? 1.0 : -1.0) + sw * 0.6;
        turn = t * (0.8 + h2 * 1.3) + h3 * 6.28;
        squash = 1.0;
        a = 0.96;
    } else if (k == 5) {                          // embers
        float v = mix(0.03, 0.12, h4);
        float up = fract(h2 + t * v);
        at.y = 1.08 - up * 1.2;
        at.x = fract(h1 + u.wind * t * 0.02 + sin(up * 9.0 + h1 * 20.0) * 0.03 + sin(up * 21.0 + h3 * 9.0) * 0.012) * 1.1 - 0.05;
        if (u.partFrom.x > 0.0) {                 // from a fire in the picture
            vec2 lo = cover(vec2(0.0), u), hi = cover(vec2(1.0), u);
            vec2 q = u.partFrom + vec2((h1 - 0.5) * u.partSpread * (0.35 + up * 1.8) + 0.018 * sin(up * 8.0 + h2 * 20.0) + 0.05 * up * u.wind, -up * up * 0.42 - 0.02 * h4);
            at = (q - lo) / (hi - lo);
        }
        s = mix(0.0012, 0.0052, z) * u.partSize;
        a = sstep(0.0, 0.12, up) * sstep(1.0, 0.45, up) * (0.55 + 0.45 * sin(t * (5.0 + h1 * 9.0) + h2 * 30.0));
    } else if (k == 6) {                          // fireflies
        at = vec2(h1, 0.35 + 0.62 * h2);
        at += vec2(sin(t * (0.13 + h3 * 0.2) + h1 * 20.0) + 0.5 * sin(t * 0.37 + h4 * 12.0), cos(t * (0.11 + h4 * 0.17) + h2 * 20.0) + 0.5 * sin(t * 0.29 + h1 * 9.0)) * vec2(0.05, 0.035);
        s = mix(0.004, 0.012, z) * u.partSize;
        float blink = 0.5 + 0.5 * sin(t * (0.6 + h4 * 0.9) + h3 * 30.0);
        a = pow(blink, 3.0) * mix(0.6, 1.0, z);
    } else if (k == 7) {                          // dust in the light
        at = vec2(fract(h1 + t * 0.006 * (0.4 + h3) + 0.02 * sin(t * 0.21 + h2 * 20.0)), fract(h2 - t * 0.007 * (0.3 + h4) + 0.02 * cos(t * 0.17 + h1 * 20.0))) * 1.1 - 0.05;
        s = mix(0.0012, 0.0075, z * z) * u.partSize;
        a = (0.35 + 0.65 * (0.5 + 0.5 * sin(t * (0.3 + h4 * 0.6) + h1 * 40.0))) * mix(0.9, 0.28, z);
    } else if (k == 8) {                          // bubbles and plankton
        float v = mix(0.012, 0.05, z) * (0.6 + h4);
        float up = fract(h2 + t * v);
        at.y = 1.1 - up * 1.2;
        at.x = fract(h1 + sin(up * 14.0 + h1 * 30.0) * 0.008) * 1.1 - 0.05;
        s = mix(0.0012, 0.007, z * z) * u.partSize;
        a = mix(0.7, 0.4, z) * (0.5 + 0.5 * h4);
    } else if (k == 9) {                          // blown sand
        float v = mix(0.10, 0.42, h4);
        at.x = fract(h1 + t * v * u.wind) * 1.3 - 0.15;
        at.y = 0.30 + 0.72 * h2 + 0.02 * sin(at.x * 9.0 + h3 * 10.0 + t * 0.4);
        s = mix(0.0006, 0.0014, z) * u.partSize;
        along = normalize(vec2(1.0, 0.10));
        squash = mix(9.0, 26.0, z);
        a = 0.30 * (0.3 + 0.7 * h3) * sstep(0.0, 0.12, at.x) * sstep(1.0, 0.85, at.x) * sstep(0.35, 0.8, 0.5 + 0.5 * sin(t * 0.33 + h1 * 6.0));
    } else if (k == 11) {                         // paper lanterns
        int own = i / 2;
        bool mirror = i - own * 2 == 1;
        float m = float(own);
        h1 = hash1(m + 0.13); h2 = hash1(m * 1.7 + 5.2); h3 = hash1(m * 2.3 + 9.1); h4 = hash1(m * 3.1 + 2.7);
        z = pow(h3, 2.2);
        float up = fract(h2 + t * mix(0.006, 0.016, z));
        float sy = (u.horizon - cover(vec2(0.5, 0.0), u).y) / max(0.001, cover(vec2(0.5, 1.0), u).y - cover(vec2(0.5, 0.0), u).y);
        float low = sy + mix(-0.01, 0.30, z);
        at.y = low - up * (low + 0.16);
        at.x = fract(h1 + 0.012 * sin(t * 0.16 + h2 * 20.0) + u.wind * up * 0.10) * 1.16 - 0.08;
        s = mix(0.0045, 0.040, z) * u.partSize;
        a = sstep(0.0, 0.10, up) * sstep(1.0, 0.90, up) * (0.86 + 0.14 * sin(t * (1.6 + h4) + h1 * 50.0));
        rot = 0.07 * sin(t * 0.4 + h1 * 30.0);
        if (mirror) {
            float foot = low + 0.02;
            at.y = 2.0 * foot - at.y;
            at.x += 0.0035 * sin(t * 1.3 + at.y * 90.0 + h1 * 9.0);
            a *= 0.42 * sstep(1.05, foot, at.y);
            turn = 1.0;
        }
        squash = 1.0;
    } else if (k == 12) {                         // birds or bats
        float way = h4 > 0.5 ? 1.0 : -1.0, w = t * mix(0.05, 0.16, h3) * way + h1 * 6.28;
        at = (u.partFrom.x > 0.0 ? u.partFrom : u.breatheAt) + vec2(cos(w) * mix(0.10, 0.34, h2) / asp * 1.4, sin(w) * mix(0.03, 0.16, h4) + 0.02 * sin(t * 0.7 + h2 * 20.0));
        s = mix(0.006, 0.024, z) * u.partSize;
        rot = -0.35 * cos(w) * way;
        turn = sin(t * u.partGlow * (0.8 + 0.4 * h1) + h2 * 40.0) * (0.35 + 0.65 * sstep(-0.3, 0.5, sin(t * 0.5 + h3 * 20.0)));
        a = 0.96;
    } else {                                      // shooting stars
        float cyc = 7.0 + 9.0 * h1, q = fract(t / cyc + h2), go = q * cyc / 0.9;
        float ki = floor(t / cyc + h2);
        vec2 from = vec2(0.10 + 0.8 * hash1(n + ki * 3.1), 0.03 + 0.28 * hash1(n + ki * 7.7));
        along = normalize(vec2(-1.0, 0.42 + 0.2 * h3));
        at = from + along * go * 0.42 * vec2(1.0 / asp, 1.0);
        s = 0.0011 * u.partSize;
        squash = 95.0;
        a = go < 1.0 ? sin(PI * go) : 0.0;
        z = 0.0;
    }
    float born = sstep(0.0, 1.0, (u.growth * 1.08 + 0.10 - h4 * 0.98) * 6.0);   // more of them as the day fills up
    vec2 ex = vec2(cos(rot), sin(rot)), ey = vec2(-sin(rot), cos(rot));
    if (k == 2 || k == 9 || k == 10) { ex = along; ey = vec2(-along.y, along.x); }
    float flip = (k == 3 || k == 4) ? cos(turn) : (k == 11 || k == 12) ? turn : 1.0;
    float w = s * squash, h = s * (abs(flip) * 0.86 + 0.14);
    o.at = at;
    o.axisX = ex * w * vec2(1.0 / asp, 1.0);
    o.axisY = ey * ((k == 3 || k == 4) ? h : s) * vec2(1.0 / asp, 1.0);
    o.depth = z;
    o.alpha = a * born;
    o.seed = h1;
    o.turn = flip;
    return o;
}

// One petal of a cherry blossom: a notch at the tip, darker where it joined the flower.
vec4 petal(vec2 q, float seed, float flip, constant_ U_ u) {
    q.y += 0.06;
    float y = q.y * 0.5 + 0.5;
    float w = 0.66 * sin(PI * pow(clamp(y, 0.0, 1.0), 0.72)) + 0.02;
    float notch = 0.20 * exp(-q.x * q.x * 30.0);
    float d = min(w - abs(q.x + 0.06 * sin(y * 3.0 + seed * 6.0)), min(y - 0.02, 0.98 - notch - y));
    float a = sstep(0.0, 0.055, d);
    vec3 c = mix(u.partColor2, u.partColor, sstep(0.05, 0.75, y));
    c *= 0.95 + 0.05 * cos(q.x * 9.0 + seed * 9.0) * sstep(0.9, 0.2, y);
    c *= flip > 0.0 ? 1.03 : 0.92;
    c += 0.10 * sstep(0.2, 0.9, y) * (1.0 - abs(q.x));
    return vec4(c, a);
}

// A maple leaf, five fingers and a stem.
vec4 leaf(vec2 q, float seed, float flip, constant_ U_ u) {
    q *= 1.08;
    vec2 c = q - vec2(0.0, -0.18);
    float r = length(c), an = atan2(c.x, c.y);
    float lobe = pow(abs(cos(an * 2.5)), 0.62);
    float reach = mix(0.30, 0.98, lobe) * mix(1.0, 0.60, sstep(0.7, 2.7, abs(an)));
    reach *= 1.0 - 0.07 * abs(sin(an * 23.0));
    reach = abs(an) > 2.62 ? 0.16 : reach;
    float a = sstep(0.0, 0.05, reach - r);
    float stem = sstep(0.035, 0.012, abs(q.x + 0.05 * sin(q.y * 5.0))) * step(-0.98, -q.y) * step(-q.y, 1.0) * sstep(-0.2, -0.3, q.y);
    float vein = sstep(0.035, 0.0, abs(sin(an * 2.5)) * r) * sstep(0.9, 0.1, r);
    vec3 col = mix(u.partColor2, u.partColor, clamp(seed * 1.4 - 0.2 + 0.35 * r, 0.0, 1.0));
    col *= flip > 0.0 ? 1.0 : 0.72;
    col *= 1.0 - 0.28 * vein;
    col *= 0.84 + 0.3 * r;
    return vec4(mix(vec3(0.33, 0.16, 0.08), col, a), max(a, stem));
}

// A sky lantern: thin paper lit from below, with a glow around it.
vec4 lantern(vec2 q, float seed, float mirror, constant_ U_ u) {
    vec2 p = q * 2.1;
    if (mirror > 0.5) p.y = -p.y;
    float y = clamp(p.y * 0.5 + 0.5, 0.0, 1.0);                      // 0 top, 1 mouth
    float w = 0.66 * sqrt(clamp(1.0 - pow(1.0 - min(y * 1.9, 1.0), 2.0), 0.0, 1.0)) * mix(1.0, 0.76, sstep(0.45, 1.0, y));
    float body = sstep(0.0, 0.10, w - abs(p.x)) * sstep(1.04, 0.98, abs(p.y));
    float fold = 0.92 + 0.08 * cos(p.x / max(w, 0.05) * 9.0);
    vec3 paper = mix(u.partColor2, u.partColor, sstep(0.05, 1.0, y)) * (0.55 + 0.85 * y * y) * fold;
    paper += vec3(1.0, 0.78, 0.42) * exp(-dot((p - vec2(0.0, 0.82)) * vec2(2.4, 3.4), (p - vec2(0.0, 0.82)) * vec2(2.4, 3.4))) * 0.9;
    float halo = exp(-dot(q, q) * 5.2) * 0.30 * sstep(1.0, 0.55, length(q));
    return vec4(paper * body + u.partColor * halo * (1.0 - body), body);
}

float bird(vec2 q, float flap) {
    float x = abs(q.x);
    float wy = -flap * 0.62 * pow(x, 1.25) + 0.10 * x;
    float top = wy - 0.10 * (1.0 - x) - 0.02, low = wy + (0.20 * (1.0 - x) + 0.015) * (0.72 + 0.28 * abs(cos(x * 9.4)));
    float wing = sstep(0.0, 0.05, q.y - top) * sstep(0.0, 0.05, low - q.y) * sstep(1.0, 0.95, x);
    float body = sstep(0.17, 0.12, length(q * vec2(1.5, 0.75) - vec2(0.0, 0.03)));
    return max(wing, body);
}

// Colour already multiplied by alpha; alpha 0 adds light.
vec4 partColor(vec2 q, Part_ o, vec3 scene, constant_ U_ u) {
    if (u.pixels > 0.5) q = (floor(q * 3.5) + 0.5) / 3.5;
    float sceneDepth = scene.x;
    int k = int(u.kind + 0.5);
    float r = length(q);
    // things in the air pass behind what stands nearer
    float hide = k == 10 ? sstep(0.10, 0.02, sceneDepth) : 1.0 - sstep(0.0, 0.10, sceneDepth - (0.32 + 0.9 * o.depth));
    float a = o.alpha * hide;
    if (k == 3) { vec4 c = petal(q, o.seed, o.turn, u); a *= c.w; return vec4(c.xyz * u.shade * a, a); }
    if (k == 4) { vec4 c = leaf(q, o.seed, o.turn, u); a *= c.w; return vec4(c.xyz * u.shade * a, a); }
    if (k == 11) { if (o.turn > 0.5) a = o.alpha * sstep(0.25, 0.7, scene.y); vec4 c = lantern(q, o.seed, o.turn, u); return vec4(c.xyz * a * u.shade, c.w * a * 0.92); }
    if (k == 12) { a *= bird(q, o.turn); return vec4(u.partColor * a * u.shade, a); }
    if (k == 1) { a *= sstep(1.0, mix(0.35, 0.0, o.depth), r); return vec4(u.partColor * u.shade * a, a * 0.9); }
    if (k == 2 || k == 9) { a *= sstep(1.0, 0.1, abs(q.y)) * sstep(1.0, 0.2, abs(q.x)); return vec4(u.partColor * u.shade * a, a * 0.5); }
    if (k == 13) { a *= exp(-r * r * 3.0) * sstep(1.0, 0.55, r); return vec4(u.partColor * u.shade * a, a); }
    if (k == 5) { float g = exp(-r * r * 5.0) + 0.9 * sstep(0.42, 0.18, r); return vec4(mix(u.partColor2, u.partColor, o.seed) * g * a * u.shade, 0.0); }
    if (k == 6) { float g = exp(-r * r * 7.0) * 0.55 + sstep(0.26, 0.05, r); return vec4(u.partColor * g * a * u.shade, 0.0); }
    if (k == 7) { float disc = sstep(1.0, 0.82, r) * (0.55 + 0.45 * sstep(0.55, 0.95, r)); float g = mix(exp(-r * r * 4.0), disc, sstep(0.25, 0.6, o.depth)); return vec4(u.partColor * g * a * 0.55 * u.shade, 0.0); }
    if (k == 8) { float ring = sstep(1.0, 0.9, r) * (0.14 + 0.86 * sstep(0.62, 0.95, r)); float hi = sstep(0.3, 0.0, length(q - vec2(-0.35, -0.38))); float g = mix(exp(-r * r * 4.0), ring + hi, sstep(0.12, 0.3, o.depth)); return vec4(u.partColor * g * a * 0.6 * u.shade, 0.0); }
    float tail = pow(clamp(0.5 - q.x * 0.5, 0.0, 1.0), 2.0) * sstep(1.0, 0.0, abs(q.y)) + exp(-dot((q - vec2(-0.94, 0.0)) * vec2(22.0, 1.0), (q - vec2(-0.94, 0.0)) * vec2(22.0, 1.0)));
    return vec4(vec3(0.86, 0.93, 1.0) * tail * a * u.shade, 0.0);
}
