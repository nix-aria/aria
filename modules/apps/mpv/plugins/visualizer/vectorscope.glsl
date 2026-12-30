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
//!MAXIMUM 2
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
//!VAR float high_env
//!VAR uint tunnel_head
//!VAR float tunnel_z
//!VAR float tunnel_speed
//!VAR vec2 tunnel_bend
//!VAR vec2 cam_aim
//!VAR float cam_focal
//!VAR float cam_focal_vel
//!VAR uint pulse_head
//!VAR float pulse_pos
//!VAR float pulse_base
//!VAR float pulse_in
//!VAR float pulse_env
//!VAR float tunnel_pulse[64]
//!VAR float tunnel_rings[3072]
//!VAR vec4 tunnel_meta[48]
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
shared float bass_e, drop_e;
shared float flight, audible;
shared uint newest;
shared int spawn;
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

const float TAU = 6.28318530718;

vec3 project(uint i, uint k, vec2 lr) {
    if (viz_mode == 0) return vec3(lissajous(scaleStereo(lr)) * gain, 0.0);

    // Each vertex consumes two PCM samples. Blend towards the pairs just
    // before this loop's start, so the next pair is its first vertex.
    if (i >= 232u) {
        float t = float(i - 232u) / 24.0;
        lr = mix(lr, stereoPair((k + 512u) & 1023u), 0.5 - 0.5 * cos(0.5 * TAU * t));
    }
    vec2 scaled = scaleStereo(lr);
    float mid = 0.5 * (scaled.x + scaled.y);
    float side = 0.5 * (scaled.x - scaled.y);
    // Limit displacement, leaving each shape's resting radius independent of gain.
    float gain_mod = gain / max(1.0, gain * max(abs(scaled.x), abs(scaled.y)));
    float angle = TAU * (float(i) / 256.0) + phase * 0.14 + 0.26 * side * gain_mod;
    return vec3((0.48 + 0.32 * mid * gain_mod) * vec2(cos(angle), sin(angle)), 0.0);
}

// Each lane averages four phase-aligned stereo pairs. Crossfade the last
// six bins into the samples preceding bin zero, just like the halo closure.
float tunnelWave(uint j, uint start, uint head) {
    vec2 lr = vec2(0.0);
    for (uint n = 0u; n < 4u; n++) {
        uint at = start + 4u * j + n;
        vec2 pair = candidate[at];
        if (j >= 58u) {
            float t = float(4u * j + n - 232u) / 24.0;
            pair = mix(pair, stereoPair((head + 2u * at) & 1023u), 0.5 - 0.5 * cos(0.5 * TAU * t));
        }
        lr += pair;
    }
    vec2 scaled = scaleStereo(0.25 * lr);
    float gain_mod = gain / max(1.0, gain * max(abs(scaled.x), abs(scaled.y)));
    float bin = 4.0 + 5.0 * float(min(j, 64u - j));
    vec2 spectrum = HOOKED_tex((vec2(bin, 512.0) + 0.5) * HOOKED_pt).rg;
    float side = 0.18 * sin(TAU * float(j) / 64.0);
    return dot(scaled, vec2(0.5 + side, 0.5 - side)) * gain_mod + 0.12 * (spectrum.r + spectrum.g);
}

void spawnRings(uint i, uint start, uint head) {
    // Reuse the reduction scratch space after all lanes read the alignment.
    barrier();
    if (i < 64u && spawn > 0) work[i].x = tunnelWave(i, start, head);
    barrier();
    if (i >= 64u || spawn == 0) return;
    float raw = (6.0 * work[i].x + 4.0 * (work[(i + 63u) & 63u].x + work[(i + 1u) & 63u].x)
                 + work[(i + 62u) & 63u].x + work[(i + 2u) & 63u].x) / 16.0;
    float shock = clamp(0.65 * bass_e + 0.85 * drop_e, 0.0, 1.5);
    // Write in travel order, including when more than one slice is due.
    uint prev = (newest + 48u - uint(spawn)) % 48u;
    float wave = spawn == 48 ? raw : tunnel_rings[prev * 64u + i];
    for (int n = spawn - 1; n >= 0; n--) {
        uint slot = (newest + 48u - uint(n)) % 48u;
        float age = float(n);
        float decay = spawn == 48 ? exp2(-0.035 * age) : 1.0;
        wave = mix(wave, raw, 0.38);
        tunnel_rings[slot * 64u + i] = wave * decay;
        if (i == 0u)
            tunnel_meta[slot] = vec4(shock * decay, phase * 0.08 - 0.08 * age, audible, floor(flight) - age);
    }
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
    bool newPath = clear || last_mode == 2;
    uint head = clear ? 0u : ring_head;
    previous[i] = clear ? vec2(0.0) : prev_lr[i];
    vec3 last = clear ? vec3(0.0) : smooth_pts[i].xyz;
    if (clear) {
        if (i == 0u) {
            tunnel_head = 0u;
            tunnel_z = 0.0;
            tunnel_speed = 6.5;
            tunnel_bend = vec2(0.0);
            cam_aim = vec2(0.0);
            cam_focal = 1.55;
            cam_focal_vel = 0.0;
            pulse_head = 0u;
            pulse_pos = 0.0;
            pulse_base = 0.0;
            pulse_in = 0.0;
            pulse_env = 0.0;
        }
        if (i < 48u) tunnel_meta[i] = vec4(0.0);
        if (i < 64u) tunnel_pulse[i] = 0.0;
        for (uint j = i; j < 3072u; j += 256u) tunnel_rings[j] = 0.0;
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
                                   i >= 175u && i <= 248u ? energy : 0.0, 0.0));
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
        high_env = follow(clear ? 0.0 : high_env, levels.z / 74.0, dt, 0.012, 0.095);
        // Broadcast shape controls through the existing workgroup barrier.
        bass_e = smoothstep(0.04, 0.55, bass_env);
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
        bool silent = clear || audio_rms <= 0.001;
        audio_rms = follow(clear ? 0.0 : audio_rms, sqrt(0.5 * power.y), dt, 0.008, 0.045);
        if (viz_mode == 2) {
            // Seed the full depth on entry or after silence. Otherwise only
            // replace the ring that just passed the camera.
            bool seed = clear || last_mode != 2 || (silent && audio_rms > 0.001);
            float old = clear ? 0.0 : tunnel_z;
            float target_speed = 6.5 + 7.5 * bass_e + 8.5 * drop_e;
            float speed = follow(clear || last_mode != 2 ? 6.5 : tunnel_speed, target_speed, dt, 0.22, 0.55);
            tunnel_speed = speed;
            // Critically damped spring gives camera FOV heavier physical
            // momentum than flight speed: widens smoothly into drops and
            // coasts gracefully back during calm sections.
            bool resetCam = clear || last_mode != 2;
            float u_spd = clamp((speed - 6.5) / 14.0, 0.0, 1.0);
            float target_focal = mix(1.55, 1.18, smoothstep(0.0, 1.0, u_spd));
            if (resetCam) {
                cam_focal = 1.55;
                cam_focal_vel = 0.0;
            } else {
                float f_cur = cam_focal;
                float f_vel = cam_focal_vel;
                float tau = target_focal < f_cur ? 0.95 : 1.65;
                float omega = 2.0 / tau;
                float e = exp(-omega * dt);
                float diff = f_cur - target_focal;
                float temp = (f_vel + omega * diff) * dt;
                cam_focal_vel = (f_vel - omega * temp) * e;
                cam_focal = clamp(target_focal + (diff + temp) * e, 1.12, 1.62);
            }
            flight = old + dt * speed;
            spawn = seed ? 48 : int(floor(flight) - floor(old));
            newest = seed ? 0u : (tunnel_head + uint(spawn)) % 48u;
            // The common response already fades the entire image on wake.
            // A quiet first frame must not darken the entire seeded history.
            audible = seed && audio_rms > 0.001 ? 1.0 : smoothstep(0.001, 0.028, audio_rms);
            tunnel_head = newest;
            tunnel_z = flight;

            // Two-stage critically smooth band-reactive pulse wave that
            // spawns at the throat and propagates outward at a steady pace.
            const float sens[6] = float[6](1.0, 1.1, 2.1, 3.0, 1.85, 0.0);
            bool resetPulse = clear || last_mode != 2;
            float p_base = follow(resetPulse ? react_fast : pulse_base, react_fast, dt, 0.45, 0.45);
            pulse_base = p_base;
            float beat = max(react_fast - 0.90 * p_base, 0.0);
            float p_sig = (3.6 * beat + 0.14 * max(react_fast - 0.35, 0.0)) * sens[viz_react_band];
            float p_target = viz_react_band == 5 ? 0.0 : smoothstep(0.06, 0.60, p_sig);
            float p_prev = resetPulse ? 0.0 : pulse_env;
            float p_in = follow(resetPulse ? 0.0 : pulse_in, p_target, dt, 0.040, 0.13);
            float p_ev = follow(p_prev, p_in, dt, 0.050, 0.16);
            pulse_in = p_in;
            pulse_env = p_ev;
            if (resetPulse) {
                pulse_head = 0u;
                pulse_pos = 0.0;
                for (uint k = 0u; k < 64u; k++) tunnel_pulse[k] = 0.0;
            } else {
                float p_old = pulse_pos;
                float p_new = p_old + dt * 60.0;
                int p_steps = min(int(floor(p_new) - floor(p_old)), 64);
                uint ph = pulse_head;
                for (int s = 1; s <= p_steps; s++) {
                    ph = (ph + 1u) & 63u;
                    tunnel_pulse[ph] = mix(p_prev, p_ev, float(s) / float(p_steps));
                }
                pulse_head = ph;
                pulse_pos = mod(p_new, 64.0);
            }

            // The centreline is bend * depth². Follow 72% of the slope
            // from the eye to a point ahead, lagging the slow turn.
            float bank = phase * 0.11;
            tunnel_bend = 0.0135 * vec2(cos(bank), sin(bank));
            vec2 aim = clear || last_mode != 2 ? vec2(0.0) : cam_aim;
            cam_aim = mix(aim, 0.72 * 16.0 * tunnel_bend, 1.0 - exp(-dt / 2.6));
        }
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
    if (viz_mode == 2) {
        spawnRings(i, aligned - i, head);
        return;
    }
    vec3 point = project(i, (head + 512u + 2u * aligned) & 1023u, lr);
    prev_pts[i] = vec4(newPath ? point : last, 0.0);
    blended[i] = mix(last, point, alpha);
    barrier();
    bool closed = viz_mode == 1;
    uint left = closed ? (i - 1u) & 255u : uint(max(int(i) - 1, 0));
    uint right = closed ? (i + 1u) & 255u : min(i + 1u, 255u);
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
//!WIDTH 48
//!HEIGHT 6
//!COMPUTE 1 1 16 16
//!DESC Scope canvas decay

void decayPixel(uint idx, bool clear) {
    if (clear || audio_rms <= 0.001) {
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

void hook() {
    uvec2 xy = gl_GlobalInvocationID.xy;
    if (viz_paused != 0) return;
    // The canvas is dormant in tunnel mode. Drop stale trails on the way out.
    bool clear = initialized != 1u || last_reset != uint(viz_reset) || (last_mode == 2 && viz_mode != 2);
    if (viz_mode == 2 && !clear) return;
    if (gl_LocalInvocationIndex == 0u) imageStore(out_image, ivec2(gl_WorkGroupID.xy), vec4(0.0));
    // Each lane covers eight rows to keep the idle dispatch small.
    for (uint row = 0u; row < 768u; row += 96u) decayPixel((xy.y + row) * 768u + xy.x, clear);
}

//!HOOK MAIN
//!BIND VIZ_DECAY
//!BIND VIZ_STATE
//!SAVE VIZ_SPLAT
//!WIDTH 256
//!HEIGHT 49
//!COMPUTE 1 49 1 64
//!DESC Scope spline path splat

// Row zero holds the common response and smoothed pulse curve. Upsample the
// 64x48 audio wall with a separable C2 cubic B-spline in angle and 5-tap
// smoothing in depth across all 256 columns, storing exact float32 partial
// derivatives in .gb so VIZ_CORE computes crease-free analytical normals.
shared vec2 wallCol[48];

void cacheWall(uint i, int row) {
    if (row < 48) {
        uint slot = (tunnel_head + 1u + uint(row)) % 48u;
        float uc = float(i) * (64.0 / 255.0);
        int j0 = int(floor(uc));
        float t = fract(uc);
        uint base = slot * 64u;
        float h0 = tunnel_rings[base + (uint(j0 - 1) & 63u)];
        float h1 = tunnel_rings[base + (uint(j0)     & 63u)];
        float h2 = tunnel_rings[base + (uint(j0 + 1) & 63u)];
        float h3 = tunnel_rings[base + (uint(j0 + 2) & 63u)];
        float it = 1.0 - t;
        float t2 = t * t, t3 = t2 * t;
        float w = ((it * it * it) * h0 + (3.0 * t3 - 6.0 * t2 + 4.0) * h1
                 + (-3.0 * t3 + 3.0 * t2 + 3.0 * t + 1.0) * h2 + t3 * h3) / 6.0;
        float dw = (-0.5 * it * it * h0 + (1.5 * t2 - 2.0 * t) * h1
                  + (-1.5 * t2 + t + 0.5) * h2 + 0.5 * t2 * h3) * (64.0 / 6.28318530718);
        wallCol[row] = vec2(w, dw);
    }
    barrier();
    if (row < 48) {
        uint slot = (tunnel_head + 1u + uint(row)) % 48u;
        vec2 c_m2 = wallCol[max(row - 2, 0)];
        vec2 c_m1 = wallCol[max(row - 1, 0)];
        vec2 c_0  = wallCol[row];
        vec2 c_p1 = wallCol[min(row + 1, 47)];
        vec2 c_p2 = wallCol[min(row + 2, 47)];
        vec2 wd = (c_m2 + 4.0 * c_m1 + 6.0 * c_0 + 4.0 * c_p1 + c_p2) * 0.0625;
        float dw_drow = (-c_m2.x - 2.0 * c_m1.x + 2.0 * c_p1.x + c_p2.x) * 0.125;
        imageStore(out_image, ivec2(i, row + 1), vec4(wd.x, wd.y, dw_drow, tunnel_meta[slot].z));
    }
}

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

float samplePulseRaw(float age) {
    float f = fract(pulse_pos);
    uint h = pulse_head;
    if (age < f) return mix(pulse_env, tunnel_pulse[h], age / max(f, 0.0001));
    float back = min(age - f, 61.0);
    uint k = uint(back);
    float a = tunnel_pulse[(h - k) & 63u];
    float b = tunnel_pulse[(h - k - 1u) & 63u];
    return mix(a, b, fract(back));
}

void hook() {
    uint i = gl_GlobalInvocationID.x;
    int lane = int(gl_LocalInvocationID.y);
    if (viz_paused != 0 && (initialized != 1u || last_reset != uint(viz_reset))) {
        if (lane == 0) imageStore(out_image, ivec2(i, 0), vec4(0.0));
        return;
    }
    // Share one response between the beam and bloom, including paused redraws.
    if (lane == 0) {
        float strength = viz_react_band == 5 ? 0.0 : viz_react;
        // The higher bands average over more, quieter bins than bass.
        const float sensitivity[6] = float[6](1.0, 1.1, 2.1, 3.0, 1.85, 0.0);
        float signal = (0.85 * react_fast + 0.55 * drop_env) * sensitivity[viz_react_band];
        float drive = smoothstep(0.32, 0.90, signal);
        float light = 1.0 + strength * mix(-0.32, 1.05, drive);
        float sparkle = 1.0 + strength * 0.18 * smoothstep(0.01, 0.25, high_env);
        float bloom = 1.0 + strength * mix(-0.28, 0.90, drive);
        float audible = smoothstep(0.001, 0.028, audio_rms);
        // Tunnel mode caches the Gaussian-smoothed propagating pulse curve in
        // columns 64..127 of row 0 for single-tap hardware filtering in VIZ_CORE.
        if (viz_mode == 2) {
            if (i >= 64u && i < 128u) {
                float age = float(i - 64u);
                float smooth_p = 0.08 * samplePulseRaw(max(age - 4.5, 0.0))
                               + 0.14 * samplePulseRaw(max(age - 3.0, 0.0))
                               + 0.18 * samplePulseRaw(max(age - 1.5, 0.0))
                               + 0.20 * samplePulseRaw(age)
                               + 0.18 * samplePulseRaw(age + 1.5)
                               + 0.14 * samplePulseRaw(age + 3.0)
                               + 0.08 * samplePulseRaw(age + 4.5);
                imageStore(out_image, ivec2(i, 0), vec4(smooth_p, 0.0, 0.0, 0.0));
            } else {
                imageStore(out_image, ivec2(i, 0), vec4(audible, 1.0, 1.0, audible));
            }
        } else {
            imageStore(out_image, ivec2(i, 0), vec4(light * audible, sparkle, bloom, audible));
        }
    }
    // Commit the reset only after the decay dispatch has seen it.
    if (viz_paused == 0 && i == 0u && lane == 0) {
        initialized = 1u;
        last_reset = uint(viz_reset);
        last_mode = viz_mode;
    }
    if (viz_mode == 2) {
        cacheWall(i, lane);
        return;
    }
    if (viz_paused != 0) return;
    bool closed = viz_mode == 1;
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
    vec3 a = vertex(closed ? (i - 1u) & 255u : uint(max(int(i) - 1, 0)), t);
    vec3 b = vertex(i, t);
    vec3 c = vertex((i + 1u) & 255u, t);
    vec3 d = vertex(closed ? (i + 2u) & 255u : min(i + 2u, 255u), t);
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
        splat(p.xy, beam);
    }
}

//!HOOK MAIN
//!BIND VIZ_SPLAT
//!BIND VIZ_STATE
//!SAVE VIZ_CORE
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h
//!COMPUTE 8 8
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

const float Z_MAX = 26.0;

// Camera-relative coordinates keep the tangent on +Z. The centreline
// bends gently in one direction, while a subtle depth flare slows the
// perspective narrowing so the tunnel reads much deeper. Positive inside
// the hollow tube.
float wallSDF(vec3 pos, vec2 bend, out vec4 wall) {
    vec2 rel = pos.xy - bend * (pos.z * pos.z);
    float ang = atan(rel.y, rel.x);
    float z = pos.z + tunnel_z * 0.50;
    float u = fract((ang + (z - phase_time) * 0.08) / 6.28318530718);
    float row = clamp(pos.z * (47.0 / Z_MAX) + fract(tunnel_z), 0.0, 47.0);
    wall = VIZ_SPLAT_tex((vec2(255.0 * u, 1.0 + row) + 0.5) * VIZ_SPLAT_pt);
    float expand = 0.38 + 0.62 * sqrt(1.0 + max(pos.z, 0.0) * 0.33);
    float radius = (1.68 + 0.11 * sin(3.0 * ang + z * 0.24)
                         + 0.09 * cos(2.0 * ang - z * 0.16)) * expand
                 + 0.28 * wall.r * sqrt(expand);
    return radius - length(rel);
}

struct Surface {
    float phase;
    vec2 slope;
    float fresnel;
    float sheen;
    float pulse;
    float wave;
};

Surface tunnel(vec2 p, vec2 bend, vec3 look, vec3 right, vec3 up, float focal) {
    float z = tunnel_z * 0.50;
    vec3 ray = p.x * right + p.y * up + focal * viz_scale * look;
    vec3 rd = normalize(ray);
    float t = 0.15, prev = 0.0, last = 1.68, sheen = 0.0;
    vec4 wall;
    float d = 1.0;
    for (int i = 0; i < 76 && t < Z_MAX; i++) {
        d = wallSDF(t * rd, bend, wall);
        if (d <= 0.0) break;
        if (d < 0.18) sheen += exp(-18.0 * d);
        last = d;
        prev = t;
        t += max(d * 0.78, 0.025 + 0.016 * t);
    }
    if (d > 0.0 || t >= Z_MAX) return Surface(0.0, vec2(0.0), 0.0, 0.0, 0.0, 0.0);

    // Keep the first crossing bracketed. Secant refinement avoids
    // quantizing subpixel contour positions on shallow slopes.
    for (int k = 0; k < 2; k++) {
        float mid = mix(prev, t, last / (last - d));
        float dm = wallSDF(mid * rd, bend, wall);
        if (dm > 0.0) {
            prev = mid;
            last = dm;
        } else {
            t = mid;
            d = dm;
        }
    }
    t = mix(prev, t, last / (last - d));
    vec3 pos = t * rd;
    vec2 rel = pos.xy - bend * (pos.z * pos.z);
    float r_rel = max(length(rel), 0.0001);
    vec2 er = rel / r_rel;
    vec2 et = vec2(-er.y, er.x);
    float ang = atan(rel.y, rel.x);
    float wz = pos.z + z;
    float u = fract((ang + (wz - phase_time) * 0.08) / 6.28318530718);
    float row = clamp(pos.z * (47.0 / Z_MAX) + fract(tunnel_z), 0.0, 47.0);
    wall = VIZ_SPLAT_tex((vec2(255.0 * u, 1.0 + row) + 0.5) * VIZ_SPLAT_pt);

    // Exact analytical surface gradient from the C2 B-spline derivatives in
    // wall.gb: eliminates low-poly bilinear facets and finite-difference grain.
    float sq = sqrt(1.0 + max(pos.z, 0.0) * 0.33);
    float expand = 0.38 + 0.62 * sq;
    float sqExp = sqrt(expand);
    float dExp = 0.1023 / sq;
    float dSqExp = 0.5 * dExp / sqExp;
    float a3 = 3.0 * ang + wz * 0.24;
    float a2 = 2.0 * ang - wz * 0.16;
    float baseR = 1.68 + 0.11 * sin(a3) + 0.09 * cos(a2);
    float dBase_ang = 0.33 * cos(a3) - 0.18 * sin(a2);
    float dBase_z   = 0.0264 * cos(a3) + 0.0144 * sin(a2);
    float dw_z = 0.08 * wall.g + (47.0 / Z_MAX) * wall.b;

    float dR_ang = dBase_ang * expand + 0.28 * wall.g * sqExp;
    float dR_z   = dBase_z * expand + baseR * dExp + 0.28 * (dw_z * sqExp + wall.r * dSqExp);
    vec2 g_xy = -er + (dR_ang / r_rel) * et;
    vec3 normal = normalize(vec3(g_xy, dR_z - 2.0 * pos.z * dot(g_xy, bend)));

    // Slightly damp high-frequency audio tilt for Fresnel so highlights wrap
    // smoothly across sculpted ripples instead of forming harsh creases.
    float dR_ang_s = dBase_ang * expand + 0.14 * wall.g * sqExp;
    float dR_z_s   = dBase_z * expand + baseR * dExp + 0.14 * (dw_z * sqExp) + 0.28 * wall.r * dSqExp;
    vec2 gs_xy = -er + (dR_ang_s / r_rel) * et;
    vec3 glowNormal = normalize(vec3(gs_xy, dR_z_s - 2.0 * pos.z * dot(gs_xy, bend)));

    float depth = t * rd.z;
    float facing = abs(dot(rd, normal));
    float facingGlow = abs(dot(rd, glowNormal));
    float farFade = 1.0 - smoothstep(0.42 * Z_MAX, Z_MAX, depth);
    farFade *= farFade;
    float fresnel = pow(1.0 - smoothstep(0.0, 0.36, facingGlow), 2.5)
                  * (1.0 - smoothstep(0.55 * Z_MAX, 0.96 * Z_MAX, depth));
    // Exact derivative of unit ray rd with respect to screen coordinates,
    // projected onto the wall's tangent plane (removes wide-FOV edge aliasing).
    vec3 dz = vec3(0.0, 0.0, 1.0) + normal * rd.z / max(facing, 0.015);
    vec3 drx = right - rd * dot(right, rd);
    vec3 dry = up - rd * dot(up, rd);
    vec2 slope = vec2(dot(drx, dz), dot(dry, dz));
    slope *= 2.0 * t / (min(target_size.x, target_size.y) * length(ray));
    if (viz_rotate == 1) slope = vec2(-slope.y, slope.x);
    float fog = exp(-0.105 * depth) * farFade * smoothstep(0.02, 0.22, depth);

    // Sample the pre-smoothed pulse wave propagating outward from the throat.
    float strength = viz_react_band == 5 ? 0.0 : viz_react;
    float uDepth = log(1.0 + max(depth, 0.0) * 0.18) / 1.7369512;
    float waveAge = clamp((0.82 - uDepth) / 0.72, 0.0, 1.0) * 48.0;
    float pWave = VIZ_SPLAT_tex((vec2(64.0 + waveAge, 0.0) + 0.5) * VIZ_SPLAT_pt).r;
    float wave = pWave * strength;
    float waveLight = 1.0 + strength * mix(-0.26, 1.95, pWave);

    // Gentle foreground compression keeps near rings wide enough for strong
    // perspective foreshortening while packing distant rings into the abyss.
    float inv = 1.0 / (max(depth, 0.0) + 0.75);
    float phase = z * 2.2 + depth * 2.1 - 44.0 * inv;
    slope *= 2.1 + 44.0 * inv * inv;
    return Surface(phase, slope, fresnel, sheen, 0.65 * fog * waveLight * wall.a, wave);
}

vec3 contours(Surface hit, vec2 offset) {
    float fresnel = hit.fresnel;
    float crest = hit.wave;
    float rib = abs(fract(hit.phase + dot(hit.slope, offset)) - 0.5);
    float footprint = length(hit.slope);
    float width = clamp(footprint, 0.0001, 0.25);
    float core = 1.0 - smoothstep(0.25 * width, 1.45 * width, rib);
    float halo = exp(-rib / (0.005 + width * 0.67));
    // Merge contours smaller than a pixel into the grazing ridge.
    float blend = smoothstep(0.15, 0.45, footprint);
    core = mix(core, 0.45, blend);
    halo = mix(halo, 0.40, blend);
    vec3 age = vec3((0.65 + 0.44 * crest) * core + 2.9 * fresnel * (0.65 + 0.35 * halo),
                    (0.75 + 0.28 * crest) * core + (0.30 + 0.30 * crest) * halo + 2.5 * fresnel,
                    0.17 * halo + 0.25 * fresnel);
    return (age * vec3(0.40, 0.60, 0.72) + hit.sheen * vec3(0.001, 0.002, 0.001)) * hit.pulse;
}

vec4 phosphorColor(vec3 age, vec4 response) {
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
    vec4 response = texelFetch(VIZ_SPLAT_raw, ivec2(0), 0);
    vec4 black = vec4(0.0, 0.0, 0.0, 1.0);
    if (response.a == 0.0) {
        imageStore(out_image, xy, black);
        return;
    }
    float size = min(target_size.x, target_size.y);
    if (viz_mode == 2) {
        // Each quadrant supplies one lane of each 2x2 pixel quad. Use
        // all four rays at the throat, where a quad can span two walls.
        ivec2 halfSize = (ivec2(target_size) + 1) / 2;
        ivec2 lane = ivec2(greaterThanEqual(xy, halfSize));
        xy = 2 * (xy - lane * halfSize);
        vec3 look = normalize(vec3(cam_aim, 1.0));
        vec3 right = normalize(vec3(1.0, 0.0, -cam_aim.x));
        vec3 up = cross(look, right);
        vec2 p = (2.0 * (vec2(xy) + 1.0) - target_size) / size;
        if (viz_rotate == 1) p = vec2(p.y, -p.x);
        // Project the inner ridge near the tangent to the curved wall.
        float focal = clamp(cam_focal, 1.12, 1.62);
        vec3 ridge = vec3(17.0 * tunnel_bend, 1.0);
        vec2 centre = focal * vec2(dot(ridge, right), dot(ridge, up)) / dot(ridge, look);
        bool throat = length(p / viz_scale - centre) < 0.50;
        if (!throat && lane != ivec2(0)) return;
        if (throat) {
            vec2 offset = (2.0 * vec2(lane) - 1.0) / size;
            p += viz_rotate == 1 ? vec2(offset.y, -offset.x) : offset;
        }
        Surface hit = tunnel(p, tunnel_bend, look, right, up, focal);
        if (throat) {
            imageStore(out_image, xy + lane, phosphorColor(contours(hit, vec2(0.0)), response));
            return;
        }
        // Elsewhere project the four pixels onto a shared tangent plane.
        for (int i = 0; i < 4; i++) {
            ivec2 delta = ivec2(i & 1, i >> 1);
            if (any(greaterThanEqual(xy + delta, ivec2(target_size)))) continue;
            vec3 age = contours(hit, vec2(delta) - 0.5);
            imageStore(out_image, xy + delta, phosphorColor(age, response));
        }
        return;
    }
    vec2 uv = (vec2(xy) + 0.5) / target_size;
    vec2 p = (uv - 0.5) * target_size / (size * viz_scale);
    if (viz_rotate == 1) p = vec2(p.y, -p.x);
    if (max(abs(p.x), abs(p.y)) >= 0.5) imageStore(out_image, xy, black);
    else imageStore(out_image, xy, phosphorColor(trace(p + 0.5), response));
}

//!HOOK MAIN
//!BIND VIZ_CORE
//!SAVE VIZ_TIGHT_H
//!WIDTH OUTPUT.w 2 /
//!HEIGHT OUTPUT.h 2 /
//!DESC Scope halation X

vec4 tap(vec2 uv) {
    return VIZ_CORE_tex(uv) * step(0.0, uv.x) * step(uv.x, 1.0);
}

vec4 hook() {
    vec2 uv = VIZ_CORE_pos;
    // Isotropic sigma = 3.0 output px (linear-paired 13-tap Gaussian -> 7 taps).
    vec2 dx = vec2(VIZ_CORE_pt.x, 0.0);
    vec4 c = tap(uv) * 0.13702282;
    c += (tap(uv + dx * 1.458430) + tap(uv - dx * 1.458430)) * 0.23933732;
    c += (tap(uv + dx * 3.403985) + tap(uv - dx * 3.403985)) * 0.13944030;
    c += (tap(uv + dx * 5.351806) + tap(uv - dx * 5.351806)) * 0.05271096;
    return c;
}

//!HOOK MAIN
//!BIND VIZ_TIGHT_H
//!SAVE VIZ_TIGHT
//!WIDTH OUTPUT.w 2 /
//!HEIGHT OUTPUT.h 2 /
//!DESC Scope halation Y

vec4 tap(vec2 uv) {
    return VIZ_TIGHT_H_tex(uv) * step(0.0, uv.y) * step(uv.y, 1.0);
}

vec4 hook() {
    vec2 uv = VIZ_TIGHT_H_pos;
    // Matching sigma = 1.5 half-res texels (= 3.0 output px) -> 5 taps.
    vec2 dy = vec2(0.0, VIZ_TIGHT_H_pt.y);
    vec4 c = tap(uv) * 0.26655997;
    c += (tap(uv + dy * 1.339244) + tap(uv - dy * 1.339244)) * 0.32303062;
    c += (tap(uv + dy * 3.174285) + tap(uv - dy * 3.174285)) * 0.04368939;
    return c;
}

//!HOOK MAIN
//!BIND VIZ_TIGHT
//!SAVE VIZ_WIDE_H
//!WIDTH OUTPUT.w 4 /
//!HEIGHT OUTPUT.h 4 /
//!DESC Scope diffusion X

vec4 tap(vec2 uv) {
    return VIZ_TIGHT_tex(uv) * step(0.0, uv.x) * step(uv.x, 1.0);
}

vec4 hook() {
    vec2 uv = VIZ_TIGHT_pos;
    // 2x downscale from pre-blurred VIZ_TIGHT prevents decimation shimmer.
    // Isotropic sigma = 3.6 quarter-res texels (~14.7 output px combined) -> 9 taps.
    vec2 dx = vec2(VIZ_TIGHT_pt.x * 2.0, 0.0);
    vec4 c = tap(uv) * 0.11283128;
    c += (tap(uv + dx * 1.471097) + tap(uv - dx * 1.471097)) * 0.20525718;
    c += (tap(uv + dx * 3.432892) + tap(uv - dx * 3.432892)) * 0.14059407;
    c += (tap(uv + dx * 5.395468) + tap(uv - dx * 5.395468)) * 0.07114278;
    c += (tap(uv + dx * 7.359231) + tap(uv - dx * 7.359231)) * 0.02659033;
    return c;
}

//!HOOK MAIN
//!BIND VIZ_WIDE_H
//!SAVE VIZ_WIDE
//!WIDTH OUTPUT.w 4 /
//!HEIGHT OUTPUT.h 4 /
//!DESC Scope diffusion Y

vec4 tap(vec2 uv) {
    return VIZ_WIDE_H_tex(uv) * step(0.0, uv.y) * step(uv.y, 1.0);
}

vec4 hook() {
    vec2 uv = VIZ_WIDE_H_pos;
    vec2 dy = vec2(0.0, VIZ_WIDE_H_pt.y);
    vec4 c = tap(uv) * 0.11283128;
    c += (tap(uv + dy * 1.471097) + tap(uv - dy * 1.471097)) * 0.20525718;
    c += (tap(uv + dy * 3.432892) + tap(uv - dy * 3.432892)) * 0.14059407;
    c += (tap(uv + dy * 5.395468) + tap(uv - dy * 5.395468)) * 0.07114278;
    c += (tap(uv + dy * 7.359231) + tap(uv - dy * 7.359231)) * 0.02659033;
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
    vec4 response = texelFetch(VIZ_SPLAT_raw, ivec2(0), 0);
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
