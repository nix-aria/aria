//!PARAM viz_theme
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 5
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
//!MAXIMUM 4
0

//!PARAM viz_fps
//!TYPE DYNAMIC float
//!MINIMUM 1.0
//!MAXIMUM 1000.0
144.0

//!PARAM viz_paused
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 1
0

//!PARAM viz_reset
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 2147483647
0

//!PARAM viz_smooth
//!TYPE DYNAMIC float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.65

//!PARAM viz_react
//!TYPE DYNAMIC float
//!MINIMUM 0.0
//!MAXIMUM 2.0
1.0

//!PARAM viz_react_band
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 5
0

//!PARAM viz_scale_mode
//!TYPE DYNAMIC int
//!MINIMUM 0
//!MAXIMUM 3
0

//!PARAM viz_zoom
//!TYPE DYNAMIC float
//!MINIMUM 0.0
//!MAXIMUM 10.0
1.0

//!PARAM viz_persistence
//!TYPE DYNAMIC float
//!MINIMUM 0.1
//!MAXIMUM 5.0
1.0

//!PARAM viz_quality
//!TYPE DYNAMIC int
//!MINIMUM 2
//!MAXIMUM 5
4

//!BUFFER VIZ_STATE
//!STORAGE
//!VAR uint initialized
//!VAR uint last_reset
//!VAR int last_mode
//!VAR uint ring_head
//!VAR vec2 ring[1024]
//!VAR vec2 prev_lr[256]
//!VAR vec4 prev_pts[256]
//!VAR vec4 smooth_pts[256]
//!VAR float audio_rms
//!VAR float phase_time
//!VAR float rms_smooth
//!VAR float auto_gain
//!VAR float react_fast
//!VAR float react_slow
//!VAR float drop_env
//!VAR float bass_env
//!VAR float mid_env
//!VAR float high_env
//!VAR uint accum_r[589824]
//!VAR uint accum_g[589824]
//!VAR uint accum_b[589824]

//!HOOK MAIN
//!BIND HOOKED
//!BIND VIZ_STATE
//!SAVE VIZ_PCM
//!WIDTH 256
//!HEIGHT 1
//!COMPUTE 64 1
//!DESC Scope decode

// Each SAVE is bound by the next dispatch to order accesses to VIZ_STATE.
void hook() {
    uint i = gl_GlobalInvocationID.x;
    imageStore(out_image, ivec2(i, 0), vec4(0.0));
    if (viz_paused != 0) return;

    vec2 pcm = vec2(0.0);
    for (int y = 0; y < 256; y++) {
        vec2 uv = (vec2(i, y) + 0.5) * HOOKED_pt;
        if (HOOKED_tex(uv).r > 0.25) pcm.x = (128.0 - float(y)) / 128.0;
        if (HOOKED_tex(uv + vec2(0.0, 256.0 * HOOKED_pt.y)).r > 0.25)
            pcm.y = (128.0 - float(y)) / 128.0;
    }
    uint head = initialized == 1u && last_reset == uint(viz_reset) ? ring_head : 0u;
    ring[(head + i) & 1023u] = pcm;
}

//!HOOK MAIN
//!BIND HOOKED
//!BIND VIZ_PCM
//!BIND VIZ_STATE
//!SAVE VIZ_PATH
//!WIDTH 256
//!HEIGHT 1
//!COMPUTE 256 1
//!DESC Scope analyze and path lerp

shared vec2 candidate[384];
shared vec2 previous[256];
shared vec3 blended[256];
shared vec4 work[256];
shared float bass_e, mid_e, high_e, drop_e, wind_e;
shared float gain;
shared float alpha;
shared float correction;
shared float phase;

vec4 sumPairs(uint i, vec4 value) {
    work[i] = value;
    barrier();
    for (uint n = 128u; n > 0u; n >>= 1u) {
        if (i < n) work[i] += work[i + n];
        barrier();
    }
    vec4 result = work[0];
    barrier();
    return result;
}

vec2 sumPairs(uint i, vec2 value) {
    return sumPairs(i, vec4(value, 0.0, 0.0)).xy;
}

vec2 scaleStereo(vec2 lr) {
    vec2 a = abs(lr);
    if (viz_scale_mode == 0) lr = sign(lr) * sqrt(a);
    if (viz_scale_mode == 2) lr = sign(lr) * pow(a, vec2(1.0 / 3.0));
    if (viz_scale_mode == 3) lr = sign(lr) * log2(1.0 + a);
    return lr;
}

vec2 lissajous(vec2 lr) {
    return vec2(lr.x - lr.y, -lr.x - lr.y) * 0.5;
}

vec2 stereoPair(uint k) {
    return 0.5 * (ring[k] + ring[k + 1u]);
}

mat2 rotation(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, s, -s, c);
}

vec3 perspective(vec3 p, float radius) {
    return vec3(p.xy * (2.8 / (2.8 - p.z)), clamp(p.z / radius, -1.0, 1.0));
}

const float TAU = 6.28318530718;

vec3 nova(float u, float mid, float side) {
    float phi = TAU * u + phase * 0.22 + 0.22 * side;
    vec2 dir = vec2(cos(phi), sin(phi));
    // Six-petal Gielis curve. Bass sharpens the tips, mids and highs
    // independently reshape the alternating blades.
    float n1 = mix(1.45, 0.48, clamp(0.65 * bass_e + 0.55 * drop_e, 0.0, 1.0));
    float n2 = mix(1.55, 0.75, mid_e);
    float n3 = mix(1.55, 2.05, high_e);
    float t1 = pow(max(abs(cos(1.5 * phi)), 1e-4), n2);
    float t2 = pow(max(abs(sin(1.5 * phi)), 1e-4), n3);
    float r_sf = pow(max(t1 + t2, 1e-4), -1.0 / n1);
    float shape = r_sf / (0.55 + 0.45 * r_sf);
    float r = (0.30 + 0.30 * bass_e + 0.16 * drop_e) * shape
            + 0.22 * mid + 0.07 * mid_e * cos(3.0 * phi - phase * 0.9);
    return vec3(clamp(r, 0.02, 1.0) * dir, 0.0);
}

vec3 spiral(float u, float mid, float side) {
    float turns = 2.6 + 1.4 * wind_e + 0.9 * drop_e;
    float theta = u * TAU * turns - phase * 0.55 + 0.36 * side;
    float base = (0.03 + 0.68 * pow(u, 0.82)) * (0.76 + 0.34 * bass_e);
    float r = max(0.02, base + 0.24 * (0.30 + 0.70 * u) * mid);
    float z = 0.16 * (0.25 + 0.75 * u) * side * sin(u * TAU * 3.0 + phase * 0.8);
    vec3 p = vec3(r * cos(theta), r * sin(theta), z);
    p.yz = rotation(0.58 + 0.26 * sin(phase * 0.23)) * p.yz;
    p.xz = rotation(0.28 * cos(phase * 0.17)) * p.xz;
    return perspective(p, 0.72);
}

vec3 gyro(uint i, vec2 lr, float mid, float side) {
    uint id = i >> 6u;
    float ang = TAU * float(i & 63u) / 64.0;
    float r, z, yaw;
    float pitch = 0.0, roll = 0.0;
    if (id == 0u) {
        r = 0.34 + 0.28 * bass_e + 0.18 * drop_e + 0.20 * mid;
        z = 0.12 * side;
        yaw = phase * 0.42;
        pitch = 0.35 + 0.45 * sin(phase * 0.31 + 0.4 * bass_e);
    } else if (id == 1u) {
        r = 0.46 + 0.18 * mid_e + 0.24 * lr.x;
        z = 0.10 * lr.y;
        yaw = phase * 0.55 + 0.5 * mid_e;
        roll = 1.05 + 0.35 * cos(phase * 0.27);
    } else if (id == 2u) {
        r = 0.46 + 0.18 * mid_e + 0.24 * lr.y;
        z = 0.10 * lr.x;
        yaw = -phase * 0.50;
        roll = -1.05 + 0.35 * sin(phase * 0.29);
    } else {
        r = 0.52 + 0.24 * high_e + 0.14 * drop_e + 0.22 * side;
        z = 0.14 * mid;
        pitch = 1.35 + 0.40 * high_e;
        yaw = phase * 0.70;
        roll = phase * 0.25;
    }
    vec3 p = vec3(r * cos(ang), r * sin(ang), z);
    p.yz = rotation(pitch) * p.yz;
    p.xz = rotation(yaw) * p.xz;
    // Roll after yaw so even a perfectly circular orbit changes plane.
    p.xy = rotation(roll) * p.xy;
    p.yz = rotation(-0.70 + 0.32 * sin(phase * 0.19)) * p.yz;
    p.xz = rotation(-0.30 + phase * 0.13) * p.xz;
    return perspective(p, 0.72);
}

vec3 project(uint i, uint k, vec2 lr) {
    if (viz_mode == 0) return vec3(lissajous(scaleStereo(lr)) * gain, 0.0);

    // Each vertex consumes two PCM samples. Blend towards the pairs just
    // before this loop's start, so the next pair is its first vertex.
    if ((viz_mode == 1 || viz_mode == 2) && i >= 232u) {
        float t = float(i - 232u) / 24.0;
        lr = mix(lr, stereoPair((k + 512u) & 1023u), 0.5 - 0.5 * cos(0.5 * TAU * t));
    } else if (viz_mode == 4 && (i & 63u) >= 56u) {
        float t = float((i & 63u) - 56u) / 8.0;
        lr = mix(lr, stereoPair((k - 128u) & 1023u), 0.5 - 0.5 * cos(0.5 * TAU * t));
    }
    vec2 scaled = scaleStereo(lr);
    float mid = 0.5 * (scaled.x + scaled.y);
    float side = 0.5 * (scaled.x - scaled.y);
    // Limit displacement, leaving each shape's resting radius independent of gain.
    float gain_mod = gain / max(1.0, gain * max(abs(scaled.x), abs(scaled.y)));
    float u = float(i) / (viz_mode == 3 ? 255.0 : 256.0);
    if (viz_mode == 1) {
        float angle = TAU * u + phase * 0.14 + 0.26 * side * gain_mod;
        return vec3((0.48 + 0.32 * mid * gain_mod) * vec2(cos(angle), sin(angle)), 0.0);
    }
    if (viz_mode == 2) return nova(u, mid * gain_mod, side * gain_mod);
    if (viz_mode == 3) return spiral(u, mid * gain_mod, side * gain_mod);
    return gyro(i, scaled * gain_mod, mid * gain_mod, side * gain_mod);
}

float follow(float old, float level, float dt, float attack, float release) {
    return mix(old, level, 1.0 - exp(-dt / (level > old ? attack : release)));
}

void hook() {
    uint i = gl_LocalInvocationID.x;
    imageStore(out_image, ivec2(i, 0), vec4(0.0));
    if (viz_paused != 0) return;

    float dt = 1.0 / viz_fps;
    bool clear = initialized != 1u || last_reset != uint(viz_reset);
    // A single path cannot be interpolated as four loops without drawing
    // chords across the old path. Keep PCM and band history on a switch.
    bool newPath = clear || (viz_mode == 4) != (last_mode == 4);
    uint head = clear ? 0u : ring_head;
    previous[i] = clear ? vec2(0.0) : prev_lr[i];
    vec3 last = clear ? vec3(0.0) : smooth_pts[i].xyz;
    if (clear) {
        // Decode already filled the first block. Invalidate only older history.
        ring[256u + i] = ring[512u + i] = ring[768u + i] = vec2(0.0);
    }
    memoryBarrierBuffer();
    barrier();

    // One invocation per log-frequency bin. Row 512 is the newest spectrum.
    const ivec2 bands[6] = ivec2[6](ivec2(10, 72), ivec2(4, 42), ivec2(85, 165),
                                    ivec2(175, 248), ivec2(4, 248), ivec2(256, 256));
    ivec2 band = bands[viz_react_band];
    vec2 bin = HOOKED_tex((vec2(i, 512) + 0.5) * HOOKED_pt).rg;
    float energy = dot(bin, vec2(0.5));
    vec4 levels = sumPairs(i, vec4(int(i) >= band.x && int(i) <= band.y ? energy : 0.0,
                                   i >= 8u && i <= 68u ? energy : 0.0,
                                   i >= 80u && i <= 165u ? energy : 0.0,
                                   i >= 175u && i <= 248u ? energy : 0.0));
    if (i == 0u) {
        ring_head = (head + 256u) & 1023u;
        float level = levels.x / float(band.y - band.x + 1);
        float fast = follow(clear ? 0.0 : react_fast, level, dt, 0.012, 0.145);
        float slow = follow(clear ? level : react_slow, level, dt, 1.8, 1.8);
        float surge = max(fast - 0.90 * slow, 0.0);
        float drop = follow(clear ? 0.0 : drop_env, surge + 0.50 * fast, dt, 0.010, 0.18);
        react_fast = fast;
        react_slow = slow;
        drop_env = drop;
        bass_env = follow(clear ? 0.0 : bass_env, levels.y / 61.0, dt, 0.012, 0.145);
        mid_env = follow(clear ? 0.0 : mid_env, levels.z / 86.0, dt, 0.012, 0.115);
        high_env = follow(clear ? 0.0 : high_env, levels.w / 74.0, dt, 0.012, 0.095);
        // Broadcast shape controls through the existing workgroup barrier.
        bass_e = smoothstep(0.04, 0.55, bass_env);
        wind_e = smoothstep(0.05, 0.55, bass_env);
        mid_e = smoothstep(0.03, 0.35, mid_env);
        high_e = smoothstep(0.01, 0.25, high_env);
        drop_e = smoothstep(0.15, 0.70, drop);
        float punch = viz_react_band == 5 ? 0.0 : min(viz_react, 1.0) * smoothstep(0.24, 0.75, drop);
        phase = mod((clear ? 0.0 : phase_time) + dt * (1.0 + 0.55 * punch), 628.31853);
        phase_time = phase;
        float tau = 0.085 * pow(viz_smooth, 2.25);
        alpha = newPath ? 1.0 : 1.0 - exp(-dt * (1.0 + 0.40 * punch) / max(tau, 0.00001));
    }

    // Cache all overlapping windows once. A shift of 128 ends on the
    // newest sample, a shift of 0 starts 768 samples back.
    for (uint j = i; j < 384u; j += 256u) {
        uint k = (head + 512u + j * 2u) & 1023u;
        candidate[j] = stereoPair(k);
    }
    barrier();
    vec2 p = lissajous(scaleStereo(candidate[128u + i]));
    vec2 sampleLR = ring[(head + i) & 1023u];
    vec2 power = sumPairs(i, vec2(dot(p, p), dot(sampleLR, sampleLR))) / 256.0;
    if (i == 0u) {
        audio_rms = follow(clear ? 0.0 : audio_rms, sqrt(0.5 * power.y), dt, 0.008, 0.045);
        float desired = clamp(0.54 * inversesqrt(max(power.x, 0.0001)), 0.5, 5.0);
        gain = follow(clear ? 1.0 : auto_gain, desired, dt, 0.45, 0.04);
        auto_gain = gain;
        if (viz_zoom > 0.001) gain = viz_zoom;
    }
    barrier();

    // Phase lock at two-sample resolution. Prefer the freshest window on ties.
    float score = 1e10;
    if (i <= 128u) {
        score = 0.0001 * float(128u - i);
        if (!clear) {
            for (uint j = 0u; j < 256u; j += 4u) {
                vec2 d = candidate[i + j] - previous[j];
                score += dot(d, d);
            }
        }
    }
    work[i].xy = vec2(score, float(i));
    barrier();
    for (uint n = 128u; n > 0u; n >>= 1u) {
        if (i < n && work[i + n].x < work[i].x) work[i] = work[i + n];
        barrier();
    }
    uint aligned = uint(work[0].y) + i;
    vec2 lr = candidate[aligned];
    prev_lr[i] = lr;
    vec3 point = project(i, (head + 512u + 2u * aligned) & 1023u, lr);
    prev_pts[i] = vec4(newPath ? point : last, 0.0);
    blended[i] = mix(last, point, alpha);
    barrier();
    bool closed = viz_mode == 1 || viz_mode == 2 || viz_mode == 4;
    uint mask = viz_mode == 4 ? 63u : 255u;
    uint base = i & ~mask;
    uint left = closed ? base + ((i - 1u) & mask) : uint(max(int(i) - 1, 0));
    uint right = closed ? base + ((i + 1u) & mask) : min(i + 1u, 255u);
    vec3 filtered = 0.64 * blended[i] + 0.18 * (blended[left] + blended[right]);
    vec2 rms = sqrt(sumPairs(i, vec2(dot(point.xy, point.xy), dot(filtered.xy, filtered.xy))) / 256.0);
    if (i == 0u) {
        float envelope = mix(clear ? 0.0 : rms_smooth, rms.x, alpha);
        rms_smooth = envelope;
        float ratio = envelope / max(rms.y, 0.0001);
        correction = viz_mode == 0 ? clamp(ratio, 0.85, 1.30) * smoothstep(0.0, 0.01, envelope)
                                   : clamp(ratio, 0.95, 1.08);
    }
    barrier();
    smooth_pts[i] = vec4(filtered.xy * correction, filtered.z, 0.0);
}

//!HOOK MAIN
//!BIND VIZ_PATH
//!BIND VIZ_STATE
//!SAVE VIZ_DECAY
//!COMPONENTS 1
//!WIDTH 768
//!HEIGHT 768
//!COMPUTE 16 16
//!DESC Scope canvas decay

void hook() {
    uvec2 xy = gl_GlobalInvocationID.xy;
    imageStore(out_image, ivec2(xy), vec4(0.0));
    if (viz_paused != 0) return;
    uint idx = xy.y * 768u + xy.x;
    if (initialized != 1u || last_reset != uint(viz_reset) || audio_rms <= 0.001) {
        accum_r[idx] = accum_g[idx] = accum_b[idx] = 0u;
        return;
    }
    uvec3 age = uvec3(accum_r[idx], accum_g[idx], accum_b[idx]);
    if ((age.r | age.g | age.b) == 0u) return;
    vec3 decay = exp(-1.0 / (viz_fps * viz_persistence * vec3(0.022, 0.075, 0.220)));
    age = uvec3(vec3(age) * decay);
    accum_r[idx] = age.r;
    accum_g[idx] = age.g;
    accum_b[idx] = age.b;
}

//!HOOK MAIN
//!BIND VIZ_DECAY
//!BIND VIZ_STATE
//!SAVE VIZ_SPLAT
//!WIDTH 256
//!HEIGHT 1
//!COMPUTE 1 1 1 64
//!DESC Scope spline path splat

void deposit(uint k, float weight, vec3 beam) {
    uvec3 q = uvec3(beam * weight + 0.5);
    atomicAdd(accum_r[k], q.r);
    atomicAdd(accum_g[k], q.g);
    atomicAdd(accum_b[k], q.b);
}

void splat(vec2 p, vec3 beam) {
    if (any(lessThan(p, vec2(0.0))) || any(greaterThanEqual(p, vec2(767.0)))) return;
    uint k = uint(p.y) * 768u + uint(p.x);
    vec2 f = fract(p);
    deposit(k,        (1.0 - f.x) * (1.0 - f.y), beam);
    deposit(k + 1u,   f.x * (1.0 - f.y), beam);
    deposit(k + 768u, (1.0 - f.x) * f.y, beam);
    deposit(k + 769u, f.x * f.y, beam);
}

vec3 vertex(uint i, float t) {
    vec3 p = mix(prev_pts[i].xyz, smooth_pts[i].xyz, t);
    // Compress overshoot near the rim without clipping moving peaks flat.
    float radius = max(length(p.xy), 0.78);
    float excess = radius - 0.78;
    p.xy *= (0.78 + excess / (1.0 + 5.0 * excess)) / radius;
    return vec3(383.5 + 383.0 * p.xy, p.z);
}

void hook() {
    uint i = gl_GlobalInvocationID.x;
    int lane = int(gl_LocalInvocationID.y);
    // Share one response between the beam and bloom, including paused redraws.
    if (lane == 0) {
        if (viz_paused != 0 && (initialized != 1u || last_reset != uint(viz_reset))) {
            imageStore(out_image, ivec2(i, 0), vec4(0.0));
            return;
        }
        float strength = viz_react_band == 5 ? 0.0 : viz_react;
        // The higher bands average over more, quieter bins than bass.
        const float sensitivity[6] = float[6](1.0, 1.1, 2.1, 3.0, 1.85, 0.0);
        float signal = (0.85 * react_fast + 0.55 * drop_env) * sensitivity[viz_react_band];
        float drive = smoothstep(0.32, 0.90, signal);
        float light = 1.0 + strength * mix(-0.32, 1.05, drive);
        float sparkle = 1.0 + strength * 0.18 * smoothstep(0.01, 0.25, high_env);
        float bloom = 1.0 + strength * mix(-0.28, 0.90, drive);
        float audible = smoothstep(0.001, 0.028, audio_rms);
        imageStore(out_image, ivec2(i, 0), vec4(light * audible, sparkle, bloom, audible));
    }
    if (viz_paused != 0) return;
    // Commit the reset only after the decay dispatch has seen it.
    if (i == 0u && lane == 0) {
        initialized = 1u;
        last_reset = uint(viz_reset);
        last_mode = viz_mode;
    }
    bool closed = viz_mode == 1 || viz_mode == 2 || viz_mode == 4;
    if ((!closed && i == 255u) || audio_rms <= 0.001 || rms_smooth < 0.001) return;

    // Balance deposition against each layer's lifetime, including at low FPS.
    vec3 rate = 1.0 - exp(-1.0 / (viz_fps * vec3(0.022, 0.075, 0.220)));
    float intensity = 8192.0 * smoothstep(0.001, 0.028, rms_smooth) / float(viz_quality);
    vec3 flux = vec3(1.44, 1.62, 1.62) * intensity * rate;
    // Share the temporal slices and spline substeps across 64 lanes per segment.
    int s = lane % viz_quality + 1;
    int stride = (64 - s) / viz_quality + 1;
    float t = float(s) / float(viz_quality);
    // Match the spatial filter's wrap for all four Catmull-Rom points.
    uint mask = viz_mode == 4 ? 63u : 255u;
    uint base = i & ~mask;
    vec3 a = vertex(closed ? base + ((i - 1u) & mask) : uint(max(int(i) - 1, 0)), t);
    vec3 b = vertex(i, t);
    vec3 c = vertex(base + ((i + 1u) & mask), t);
    vec3 d = vertex(closed ? base + ((i + 2u) & mask) : min(i + 2u, 255u), t);
    vec3 m = 0.5 * (c - a);
    vec3 n = 0.5 * (d - b);
    vec3 u = 3.0 * (c - b) - 2.0 * m - n;
    vec3 v = 2.0 * (b - c) + m + n;
    float len = length(c.xy - b.xy);
    int steps = clamp(int(ceil(1.08 * len + 0.15 * (length(m.xy) + length(n.xy)))), 1, 512);
    // Cap total energy per segment even when all samples hit one pixel.
    vec3 beam = flux * min(1.0 / (1.0 + 0.016 * len), 48.0 / float(steps));
    for (int j = lane / viz_quality; j < steps; j += stride) {
        float f = (float(j) + 0.5) / float(steps);
        vec3 p = b + f * (m + f * (u + f * v));
        vec3 shade = vec3(1.0);
        if (viz_mode == 3 || viz_mode == 4) {
            shade = mix(vec3(0.24, 0.42, 0.72), vec3(1.30, 1.15, 0.95),
                        smoothstep(-1.0, 1.0, p.z));
        }
        splat(p.xy, beam * shade);
    }
}

//!HOOK MAIN
//!BIND VIZ_SPLAT
//!BIND VIZ_STATE
//!SAVE VIZ_CORE
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h
//!COMPUTE 32 8
//!DESC Scope beam

vec3 phosphor(uint k) {
    return vec3(accum_r[k], accum_g[k], accum_b[k]) / 8192.0;
}

vec3 trace(vec2 p) {
    vec2 pixel = p * 767.0;
    uint k = uint(pixel.y) * 768u + uint(pixel.x);
    vec2 f = fract(pixel);
    return mix(mix(phosphor(k), phosphor(k + 1u), f.x),
               mix(phosphor(k + 768u), phosphor(k + 769u), f.x), f.y);
}

vec4 render(vec2 uv) {
    vec2 p = (uv - 0.5) * target_size / (min(target_size.x, target_size.y) * viz_scale);
    if (viz_rotate == 1) p = vec2(p.y, -p.x);
    vec4 response = VIZ_SPLAT_tex(vec2(0.5));
    if (max(abs(p.x), abs(p.y)) >= 0.5 || response.a == 0.0)
        return vec4(0.0, 0.0, 0.0, 1.0);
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
    } else if (viz_theme == 5) {
        hot = vec3(1.15, 0.72, 0.72);
        mid = vec3(1.90, 0.030, 0.055);
        tail = vec3(0.85, 0.004, 0.025);
    }

    float core = min(age.r * age.r, 4.0) * response.g;
    float ribbon = min(age.r + 0.65 * age.g, 2.5);
    float ghost = min(0.45 * age.g + 0.70 * age.b, 1.5);
    return vec4(response.r * (hot * core + mid * ribbon + tail * ghost), 1.0);
}

void hook() {
    ivec2 xy = ivec2(gl_GlobalInvocationID.xy);
    if (xy.x >= int(target_size.x) || xy.y >= int(target_size.y)) return;
    imageStore(out_image, xy, render((vec2(xy) + 0.5) / target_size));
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
//!BIND VIZ_SPLAT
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
    float ticks = hairline(min(p.x, p.y)) * clamp(7.0 - max(p.x, p.y), 0.0, 1.0);
    if (viz_mode == 0) return max(ring, max(ticks, diag * 0.63));
    float cardinal = hairline(min(p.x, p.y)) * inside * clamp(r - radius + 12.0, 0.0, 1.0);
    return max(ring, max(ticks, cardinal * 0.72));
}

vec4 hook() {
    vec2 pixel = VIZ_CORE_pos * target_size;
    vec3 core = VIZ_CORE_tex(VIZ_CORE_pos).rgb;
    vec3 tight = VIZ_TIGHT_tex(VIZ_TIGHT_pos).rgb;
    vec3 wide = VIZ_WIDE_tex(VIZ_WIDE_pos).rgb;
    vec4 response = VIZ_SPLAT_tex(vec2(0.5));
    float bloom = response.b;
    vec3 glow = viz_bloom * bloom * (0.44 * tight + 0.56 * wide);
    vec3 x = viz_exposure * (core + glow);
    // A black-preserving filmic shoulder with a soft approach to display white.
    vec3 color = x * (2.51 * x + 0.42) / (x * (2.51 * x + 1.14) + 0.25);
    if (viz_grid > 0.001) {
        color += viz_grid * response.a * etching(pixel) * (0.40 + min(glow * 1.15, vec3(0.58))) * (1.0 - color);
    }
    float ign = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
    color += (ign - 0.5) / 255.0 * step(0.00001, color);
    return vec4(color, 1.0);
}
