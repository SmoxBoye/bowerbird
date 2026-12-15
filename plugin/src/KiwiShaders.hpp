#pragma once

namespace Kiwi::Shaders {

    // Fullscreen triangle without any VBO/attribute state.
    inline constexpr const char* FULLSCREEN_VERT = R"GLSL(#version 300 es
precision highp float;

out vec2 v_uv;

void main() {
    vec2 pos = vec2(
        (gl_VertexID == 1) ? 3.0 : -1.0,
        (gl_VertexID == 2) ? 3.0 : -1.0
    );
    v_uv = pos * 0.5 + 0.5;
    gl_Position = vec4(pos, 0.0, 1.0);
}
)GLSL";

    // Pass 1a: Convert captured screen frame to scene-linear luminance and
    // seed the multi-scale (mean_L, mean_L^2) variance pyramid at 1/4 res.
    // Transfer isolation here keeps all downstream math linear & HDR-ready.
    inline constexpr const char* LUM_SEED_FRAG = R"GLSL(#version 300 es
precision highp float;

in vec2 v_uv;
out vec2 fragOut;

uniform sampler2D u_srcTex;
uniform vec2      u_texelSize;
uniform int       u_transferMode; // 0 = sRGB SDR, 1 = EXT_LINEAR
uniform float     u_refWhite;     // 1.0 for SDR

vec3 toLinear(vec3 c) {
    if (u_transferMode == 1) {
        return max(c, vec3(0.0)) / max(u_refWhite, 0.001);
    }
    vec3 lo = c / 12.92;
    vec3 hi = pow(max((c + 0.055) / 1.055, vec3(0.0)), vec3(2.4));
    return mix(lo, hi, step(vec3(0.04045), c));
}

float luminance(vec3 lin) {
    return max(0.0, dot(lin, vec3(0.2126, 0.7152, 0.0722)));
}

void main() {
    // 4-tap bilinear box filter (covers 4x4 source pixels per output texel)
    vec2 o = u_texelSize * 1.0;
    float l0 = luminance(toLinear(texture(u_srcTex, v_uv + vec2(-o.x, -o.y)).rgb));
    float l1 = luminance(toLinear(texture(u_srcTex, v_uv + vec2( o.x, -o.y)).rgb));
    float l2 = luminance(toLinear(texture(u_srcTex, v_uv + vec2(-o.x,  o.y)).rgb));
    float l3 = luminance(toLinear(texture(u_srcTex, v_uv + vec2( o.x,  o.y)).rgb));

    float meanL  = 0.25 * (l0 + l1 + l2 + l3);
    float meanL2 = 0.25 * (l0 * l0 + l1 * l1 + l2 * l2 + l3 * l3);
    fragOut = vec2(meanL, meanL2);
}
)GLSL";

    // Pass 1b: Hierarchical 4-tap bilinear box downsample of (mean_L, mean_L^2).
    // Linearity of expectation preserves exact block mean and block variance
    // sigma^2 = max(0, mean_L^2 - mean_L^2) across every pyramid level.
    inline constexpr const char* DOWNSAMPLE_FRAG = R"GLSL(#version 300 es
precision highp float;

in vec2 v_uv;
out vec2 fragOut;

uniform sampler2D u_srcTex;
uniform vec2      u_texelSize;

void main() {
    vec2 o = u_texelSize * 1.0;
    vec2 s0 = texture(u_srcTex, v_uv + vec2(-o.x, -o.y)).rg;
    vec2 s1 = texture(u_srcTex, v_uv + vec2( o.x, -o.y)).rg;
    vec2 s2 = texture(u_srcTex, v_uv + vec2(-o.x,  o.y)).rg;
    vec2 s3 = texture(u_srcTex, v_uv + vec2( o.x,  o.y)).rg;
    fragOut = 0.25 * (s0 + s1 + s2 + s3);
}
)GLSL";

    // Pass 2: Temporal flashbang & adaptation envelope (16x16 RG16F ping-pong).
    // .r = adapted tile luminance (asymmetric attack/release EMA)
    // .g = instant flash suppression factor (0..1), frame-1 spike catch + smooth release
    inline constexpr const char* TEMPORAL_FRAG = R"GLSL(#version 300 es
precision highp float;

in vec2 v_uv;
out vec2 fragOut;

uniform sampler2D u_currGridTex; // 16x16 current (meanL, meanL2)
uniform sampler2D u_prevTempTex; // 16x16 previous (adaptedL, flashSuppress)
uniform float     u_dt;          // seconds
uniform float     u_attackSec;
uniform float     u_releaseSec;
uniform float     u_flashStrength;
uniform int       u_flashEnabled;
uniform int       u_resetHistory;

void main() {
    float currL = texture(u_currGridTex, v_uv).r;

    if (u_resetHistory != 0) {
        fragOut = vec2(currL, 0.0);
        return;
    }

    vec2 prev = texture(u_prevTempTex, v_uv).rg;
    float prevAdapted = prev.r;
    float prevFlash   = prev.g;

    float dt = clamp(u_dt, 0.0005, 0.25);
    float attackAlpha  = 1.0 - exp(-dt / max(u_attackSec, 0.005));
    float releaseAlpha = 1.0 - exp(-dt / max(u_releaseSec, 0.05));

    // Asymmetric EMA: adapts upward quickly to catch bright transitions,
    // relaxes downward slowly to avoid flicker/pumping.
    float alpha      = (currL > prevAdapted) ? attackAlpha : releaseAlpha;
    float newAdapted = mix(prevAdapted, currL, alpha);

    float newFlash = 0.0;
    if (u_flashEnabled != 0 && u_flashStrength > 0.001) {
        // Sudden upward luminance jump triggers immediately on frame 1.
        // Onset at 0.22 linear ignores normal YouTube scene cuts and scrolling
        // while catching genuine dark-to-white page flashes and in-game flashbangs.
        float spike = max(0.0, currL - prevAdapted);
        float darkContext = mix(1.0, 0.70, smoothstep(0.10, 0.60, prevAdapted));
        float instantFlash = smoothstep(0.22, 0.62, spike * darkContext) * u_flashStrength;
        float decayedFlash = prevFlash * exp(-dt / max(u_releaseSec * 0.85, 0.05));
        newFlash = clamp(max(instantFlash, decayedFlash), 0.0, 1.0);
    }

    fragOut = vec2(newAdapted, newFlash);
}
)GLSL";

    // Pass 3: Zero-artifact perceptual adaptive exposure + flashbang guard.
    // Driven smoothly by total screen light energy (temporally adapted global APL):
    //  - Completely inactive (0.0) in dark mode, YouTube videos, and dark games
    //  - Smoothly fades in as total screen light rises (white webpages, sunlit skies)
    //  - Strictly monotonic, contrast-preserving perceptual scaling so black AND grey
    //    text on light-mode pages keep full crispness, and videos/photos NEVER get
    //    halos or grey stains
    //  - Gentle shadow protection keeps dark sidebars/elements lifted
    //  - Independent screen-uniform Flashbang Guard catches sudden flashes on frame 1
    inline constexpr const char* COMPOSITE_FRAG = R"GLSL(#version 300 es
precision highp float;

in vec2 v_uv;
out vec4 fragColor;

uniform sampler2D u_srcTex;      // Full-res captured frame
uniform sampler2D u_localTex;    // 1/16 scale (optional micro-contrast)
uniform sampler2D u_gridTex;     // 16x16 macro grid (reserved)
uniform sampler2D u_globalTex;   // 1x1 temporally adapted (adaptedAPL, globalFlash)
uniform sampler2D u_temporalTex; // 16x16 temporal grid (reserved)

uniform int   u_transferMode;    // 0 = sRGB SDR, 1 = EXT_LINEAR
uniform float u_refWhite;        // 1.0 for SDR
uniform float u_mix;             // 0..1 smooth toggle fade
uniform float u_ceiling;         // perceptual sRGB cap when fully active (0.20..1.00)
uniform float u_aggressiveness;  // 0..1 total screen light-energy fade-in sensitivity
uniform float u_areaSensitivity; // 0..1 shadow protection (lifts darks while taming whites)
uniform float u_microContrast;   // 0..1 optional subtle local contrast (0 = untouched font AA)
uniform int   u_flashEnabled;

vec3 toLinear(vec3 c) {
    if (u_transferMode == 1) {
        return max(c, vec3(0.0)) / max(u_refWhite, 0.001);
    }
    vec3 lo = c / 12.92;
    vec3 hi = pow(max((c + 0.055) / 1.055, vec3(0.0)), vec3(2.4));
    return mix(lo, hi, step(vec3(0.04045), c));
}

vec3 fromLinear(vec3 lin) {
    if (u_transferMode == 1) {
        return max(lin, vec3(0.0)) * max(u_refWhite, 0.001);
    }
    vec3 c  = max(lin, vec3(0.0));
    vec3 lo = c * 12.92;
    vec3 hi = 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055;
    return clamp(mix(lo, hi, step(vec3(0.0031308), c)), 0.0, 1.0);
}

float srgbScalarToLinear(float s) {
    float c = max(s, 0.0);
    return (c <= 0.04045) ? (c / 12.92) : pow((c + 0.055) / 1.055, 2.4);
}

float linearScalarToSrgb(float l) {
    float c = max(l, 0.0);
    return (c <= 0.0031308) ? (c * 12.92) : (1.055 * pow(c, 1.0 / 2.4) - 0.055);
}

// Interleaved Gradient Noise (Jorge Jimenez) for banding-free 8-bit SDR output.
float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
    vec4 srcSample = texture(u_srcTex, v_uv);
    vec3 lin = toLinear(srcSample.rgb);
    float L  = max(0.0, dot(lin, vec3(0.2126, 0.7152, 0.0722)));
    float Yp = linearScalarToSrgb(L);

    vec2  globalStat  = texture(u_globalTex, vec2(0.5)).rg;
    float adaptedAPL  = max(0.0, globalStat.r);
    float globalFlash = (u_flashEnabled != 0) ? clamp(globalStat.g, 0.0, 1.0) : 0.0;

    // 1. Permissive total screen light-energy fade-in:
    //    - Dark mode (~0.07 APL), YouTube videos (~0.14-0.22 APL), and dark games
    //      sit below energyStart -> energyGate == 0.0 (100% untouched!).
    //    - Bright webpages (~0.50-0.80 APL) and sunlit skies smoothly cross
    //      energyStart -> energyFull and fade Kiwi in like adaptive sunglasses.
    float energyStart = mix(0.36, 0.16, u_aggressiveness);
    float energyFull  = energyStart + 0.30;
    float energyGate  = smoothstep(energyStart, energyFull, adaptedAPL);

    // Independent Flashbang Guard engages immediately on frame 1 for sudden
    // full-screen brightness spikes (white page load, in-game flashbang).
    float activeAmt = max(energyGate, globalFlash);

    if (activeAmt <= 0.0005 || u_mix <= 0.0005) {
        fragColor = srcSample;
        return;
    }

    // 2. Effective perceptual cap (100% spatially uniform -> zero halos, zero stains):
    float flashCap = clamp(1.0 - globalFlash * 0.58, 0.25, 1.0);
    float steadyCap = mix(1.0, u_ceiling, energyGate);
    float effCeilP = clamp(min(steadyCap, flashCap), 0.20, 1.0);

    // 3. Strictly monotonic, contrast-preserving perceptual curve:
    //    Y_out = effCeilP * pow(Yp, shadowGamma)
    //    - At shadowGamma == 1.0: pure proportional exposure (100% exact contrast
    //      preservation for black text, grey subtitles, borders, photos, & videos).
    //    - With shadowGamma slightly < 1.0 (from u_areaSensitivity): gently keeps
    //      dark sidebars and shadows lifted while still pulling bright whites all the
    //      way down to effCeilP — strictly monotonic and 100% halo-free.
    float depth       = 1.0 - effCeilP;
    float shadowGamma = mix(1.0, 0.78, u_areaSensitivity * depth);

    float Y_norm = min(Yp, 1.0);
    float Y_out  = effCeilP * pow(max(Y_norm, 0.0), shadowGamma);
    // HDR headroom extension (Yp > 1.0 rolls off smoothly without hard clipping)
    if (Yp > 1.0) {
        float excess = Yp - 1.0;
        Y_out = effCeilP * (1.0 + 0.15 * (excess / (excess + 0.5)));
    }

    float L_target = srgbScalarToLinear(Y_out);

    // 4. Optional subtle micro-contrast (off by default to keep font AA razor sharp)
    if (u_microContrast > 0.001 && L_target < L) {
        float localMean  = max(0.0, texture(u_localTex, v_uv).r);
        float compRatio  = clamp(1.0 - L_target / max(L, 0.002), 0.0, 1.0);
        float darkDetail = clamp((L + 0.004) / (localMean + 0.004), 0.82, 1.0);
        L_target = L_target * pow(darkDetail, u_microContrast * compRatio * 0.35);
    }

    // 5. Hue-neutral luminance scaling in linear light
    float scale  = (L > 1e-5) ? (L_target / L) : 1.0;
    vec3  outLin = mix(lin, lin * scale, u_mix);
    vec3  outCol = fromLinear(outLin);

    // 6. Subtle triangular IGN dither for 8-bit SDR to eliminate gradient banding
    if (u_transferMode == 0 && scale < 0.999) {
        float n1  = ign(gl_FragCoord.xy);
        float n2  = ign(gl_FragCoord.xy + vec2(17.0, 31.0));
        float tri = (n1 - n2) * (0.75 / 255.0);
        outCol = clamp(outCol + vec3(tri), 0.0, 1.0);
    }

    fragColor = vec4(outCol, srcSample.a);
}
)GLSL";

} // namespace Kiwi::Shaders
