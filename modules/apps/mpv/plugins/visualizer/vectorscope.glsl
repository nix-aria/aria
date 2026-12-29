//!PARAM viz_theme
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 4
0

//!PARAM viz_bloom
//!TYPE DYNAMIC float
//!MINIMUM 0.0
//!MAXIMUM 2.0
1.0

//!PARAM viz_exposure
//!TYPE DYNAMIC float
//!MINIMUM 0.3
//!MAXIMUM 3.0
1.15

//!PARAM viz_scale
//!TYPE DYNAMIC float
//!MINIMUM 0.5
//!MAXIMUM 1.5
0.90

//!PARAM viz_grid
//!TYPE DYNAMIC float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.0

//!PARAM viz_rotate
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 1
0

//!PARAM viz_mode
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 2
0

//!HOOK MAIN
//!BIND HOOKED
//!SAVE VIZ_CORE
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h
//!DESC Scope beam

// Catmull-Rom with the central two weights folded into a linear sample.
// Omit the four small corner lobes and renormalize to preserve constant fields.
vec3 trace(vec2 uv) {
    vec2 pixel = uv * HOOKED_size - 0.5;
    vec2 f = fract(pixel);
    vec2 base = floor(pixel) + 0.5;
    vec2 w0 = -0.5 * f * (1.0 - f) * (1.0 - f);
    vec2 w3 = -0.5 * f * f * (1.0 - f);
    vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
    vec2 w12 = 1.0 - w0 - w3;
    vec2 a = (base - 1.0) * HOOKED_pt;
    vec2 b = (base + w2 / w12) * HOOKED_pt;
    vec2 c = (base + 2.0) * HOOKED_pt;
    vec3 sum = HOOKED_tex(b).rgb * (w12.x * w12.y);
    sum += HOOKED_tex(vec2(a.x, b.y)).rgb * (w0.x * w12.y);
    sum += HOOKED_tex(vec2(c.x, b.y)).rgb * (w3.x * w12.y);
    sum += HOOKED_tex(vec2(b.x, a.y)).rgb * (w12.x * w0.y);
    sum += HOOKED_tex(vec2(b.x, c.y)).rgb * (w12.x * w3.y);
    return clamp(sum / (w12.x + w12.y - w12.x * w12.y), 0.0, 1.0);
}

vec4 hook() {
    vec2 p = (HOOKED_pos - 0.5) * target_size / (min(target_size.x, target_size.y) * viz_scale);
    if (viz_rotate == 1) p = vec2(p.y, -p.x);
    if (max(abs(p.x), abs(p.y)) > 0.5) return vec4(0.0, 0.0, 0.0, 1.0);
    vec3 age = trace(p + 0.5);

    vec3 hot = vec3(0.92, 0.99, 1.00);
    vec3 mid = vec3(0.035, 0.66, 1.00);
    vec3 tail = vec3(0.055, 0.095, 0.65);
    if (viz_theme == 1) {
        hot = vec3(0.83, 1.00, 0.91);
        mid = vec3(0.05, 1.00, 0.32);
        tail = vec3(0.01, 0.36, 0.25);
    } else if (viz_theme == 2) {
        hot = vec3(1.00, 0.93, 0.75);
        mid = vec3(1.00, 0.44, 0.035);
        tail = vec3(0.75, 0.075, 0.005);
    } else if (viz_theme == 3) {
        hot = vec3(1.00);
        mid = vec3(0.69);
        tail = vec3(0.20);
    } else if (viz_theme == 4) {
        hot = vec3(1.00, 0.83, 0.96);
        mid = vec3(0.72, 0.075, 1.00);
        tail = vec3(0.22, 0.015, 0.68);
    }

    // In linear light, a single crossing stays colorful. Repeated hits
    // concentrate energy in the white core and feed the glass bloom.
    float r2 = age.r * age.r;
    float core = r2 * (0.45 + 3.2 * r2);
    float ribbon = age.r * 0.95 + age.g * age.g * 0.90;
    float ghost = age.g * 0.62 + age.b * 0.85;
    return vec4(hot * core + mid * ribbon + tail * ghost, 1.0);
}

//!HOOK MAIN
//!BIND VIZ_CORE
//!SAVE VIZ_TIGHT_H
//!WIDTH OUTPUT.w 2 /
//!HEIGHT OUTPUT.h 2 /
//!DESC Scope halation X

vec4 hook() {
    vec2 uv = VIZ_CORE_pos;
    // Isotropic sigma = 3.0 output px (linear-paired 13-tap Gaussian -> 7 taps).
    vec2 dx = vec2(VIZ_CORE_pt.x, 0.0);
    vec4 c = VIZ_CORE_tex(uv) * 0.13702282;
    c += (VIZ_CORE_tex(uv + dx * 1.458430) + VIZ_CORE_tex(uv - dx * 1.458430)) * 0.23933732;
    c += (VIZ_CORE_tex(uv + dx * 3.403985) + VIZ_CORE_tex(uv - dx * 3.403985)) * 0.13944030;
    c += (VIZ_CORE_tex(uv + dx * 5.351806) + VIZ_CORE_tex(uv - dx * 5.351806)) * 0.05271096;
    return c;
}

//!HOOK MAIN
//!BIND VIZ_TIGHT_H
//!SAVE VIZ_TIGHT
//!WIDTH OUTPUT.w 2 /
//!HEIGHT OUTPUT.h 2 /
//!DESC Scope halation Y

vec4 hook() {
    vec2 uv = VIZ_TIGHT_H_pos;
    // Matching sigma = 1.5 half-res texels (= 3.0 output px) -> 5 taps.
    vec2 dy = vec2(0.0, VIZ_TIGHT_H_pt.y);
    vec4 c = VIZ_TIGHT_H_tex(uv) * 0.26655997;
    c += (VIZ_TIGHT_H_tex(uv + dy * 1.339244) + VIZ_TIGHT_H_tex(uv - dy * 1.339244)) * 0.32303062;
    c += (VIZ_TIGHT_H_tex(uv + dy * 3.174285) + VIZ_TIGHT_H_tex(uv - dy * 3.174285)) * 0.04368939;
    return c;
}

//!HOOK MAIN
//!BIND VIZ_TIGHT
//!SAVE VIZ_WIDE_H
//!WIDTH OUTPUT.w 4 /
//!HEIGHT OUTPUT.h 4 /
//!DESC Scope diffusion X

vec4 hook() {
    vec2 uv = VIZ_TIGHT_pos;
    // 2x downscale from pre-blurred VIZ_TIGHT prevents decimation shimmer.
    // Isotropic sigma = 3.6 quarter-res texels (~14.7 output px combined) -> 9 taps.
    vec2 dx = vec2(VIZ_TIGHT_pt.x * 2.0, 0.0);
    vec4 c = VIZ_TIGHT_tex(uv) * 0.11283128;
    c += (VIZ_TIGHT_tex(uv + dx * 1.471097) + VIZ_TIGHT_tex(uv - dx * 1.471097)) * 0.20525718;
    c += (VIZ_TIGHT_tex(uv + dx * 3.432892) + VIZ_TIGHT_tex(uv - dx * 3.432892)) * 0.14059407;
    c += (VIZ_TIGHT_tex(uv + dx * 5.395468) + VIZ_TIGHT_tex(uv - dx * 5.395468)) * 0.07114278;
    c += (VIZ_TIGHT_tex(uv + dx * 7.359231) + VIZ_TIGHT_tex(uv - dx * 7.359231)) * 0.02659033;
    return c;
}

//!HOOK MAIN
//!BIND VIZ_WIDE_H
//!SAVE VIZ_WIDE
//!WIDTH OUTPUT.w 4 /
//!HEIGHT OUTPUT.h 4 /
//!DESC Scope diffusion Y

vec4 hook() {
    vec2 uv = VIZ_WIDE_H_pos;
    vec2 dy = vec2(0.0, VIZ_WIDE_H_pt.y);
    vec4 c = VIZ_WIDE_H_tex(uv) * 0.11283128;
    c += (VIZ_WIDE_H_tex(uv + dy * 1.471097) + VIZ_WIDE_H_tex(uv - dy * 1.471097)) * 0.20525718;
    c += (VIZ_WIDE_H_tex(uv + dy * 3.432892) + VIZ_WIDE_H_tex(uv - dy * 3.432892)) * 0.14059407;
    c += (VIZ_WIDE_H_tex(uv + dy * 5.395468) + VIZ_WIDE_H_tex(uv - dy * 5.395468)) * 0.07114278;
    c += (VIZ_WIDE_H_tex(uv + dy * 7.359231) + VIZ_WIDE_H_tex(uv - dy * 7.359231)) * 0.02659033;
    return c;
}

//!HOOK MAIN
//!BIND VIZ_CORE
//!BIND VIZ_TIGHT
//!BIND VIZ_WIDE
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h
//!DESC Scope glass

float hairline(float d) {
    return max(1.0 - abs(d), 0.0);
}

float etching(vec2 pixel) {
    float radius = 0.5 * min(target_size.x, target_size.y) * viz_scale;
    vec2 p = abs(pixel - target_size * 0.5);
    float r = length(p);
    float inside = clamp(radius - r, 0.0, 1.0);
    float ring = hairline(r - radius) + 0.48 * hairline(r - radius * 0.5);
    float diag = hairline((p.x - p.y) * 0.707107) * inside;
    float axes = viz_mode == 1 ? hairline(min(p.x, p.y)) * inside : diag;
    float ticks = hairline(min(p.x, p.y)) * clamp(7.0 - max(p.x, p.y), 0.0, 1.0);
    return max(ring, max(ticks, axes * 0.63));
}

vec4 hook() {
    vec2 pixel = VIZ_CORE_pos * target_size;
    vec3 core = VIZ_CORE_tex(VIZ_CORE_pos).rgb;
    vec3 tight = VIZ_TIGHT_tex(VIZ_TIGHT_pos).rgb;
    vec3 wide = VIZ_WIDE_tex(VIZ_WIDE_pos).rgb;
    vec3 glow = viz_bloom * (0.44 * tight + 0.56 * wide);
    vec3 x = viz_exposure * (core + glow);
    // A black-preserving filmic shoulder with a soft approach to display white.
    vec3 color = x * (2.51 * x + 0.42) / (x * (2.51 * x + 1.14) + 0.25);
    if (viz_grid > 0.001) {
        color += viz_grid * etching(pixel) * (0.40 + min(glow * 1.15, vec3(0.58))) * (1.0 - color);
    }
    float ign = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
    color += (ign - 0.5) / 255.0 * step(0.00001, color);
    return vec4(color, 1.0);
}
