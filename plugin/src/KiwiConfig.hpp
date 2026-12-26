#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <string>
#include <string_view>

namespace Kiwi {

    // Transfer mode passed to shaders. Isolating EOTF/OETF here keeps the
    // luminance pyramid, temporal envelope, and soft-knee curve completely
    // scene-linear so HDR (PQ / scRGB) can be added cleanly later.
    enum class eTransferMode : int32_t {
        SRGB       = 0, // Standard SDR sRGB / Gamma 2.2 framebuffer
        EXT_LINEAR = 1, // Already linear FP16 workbuffer (HDR/CM pipeline)
        // Future: ST2084_PQ = 2
    };

    struct SParams {
        bool        enabled = false;
        std::string preset  = "balanced";

        // Steady highlight dampening (Pass 1 + Pass 3)
        float ceiling         = 0.68f; // 0.20 .. 1.00 (perceptual sRGB cap on bright screens; 0.68 = ~58% less light)
        float aggressiveness  = 0.45f; // 0.00 .. 1.00 (total screen light-energy threshold where Kiwi fades in)
        float areaSensitivity = 0.50f; // 0.00 .. 1.00 (shadow protection: keeps darks/sidebars lifted while taming whites)
        float microContrast   = 0.00f; // 0.00 .. 1.00 (optional subtle texture boost; 0 keeps font AA untouched)

        // Temporal flashbang protection (Pass 2) — independent of steady dampening
        bool  flashEnabled   = true;
        float flashStrength  = 0.75f; // 0.00 .. 1.00 (frame-1 spike clamp strength)
        float flashAttackMs  = 40.0f; // 10.0 .. 300.0 ms
        float flashReleaseMs = 1200.0f; // 200.0 .. 4000.0 ms

        // Ergonomics
        float toggleFadeMs = 150.0f; // 0.0 .. 600.0 ms

        static float sanitizeClamp(float v, float lo, float hi, float fallback) {
            if (!std::isfinite(v))
                return fallback;
            return std::clamp(v, lo, hi);
        }

        void clamp() {
            ceiling         = sanitizeClamp(ceiling, 0.20f, 1.00f, 0.68f);
            aggressiveness  = sanitizeClamp(aggressiveness, 0.00f, 1.00f, 0.45f);
            areaSensitivity = sanitizeClamp(areaSensitivity, 0.00f, 1.00f, 0.50f);
            microContrast   = sanitizeClamp(microContrast, 0.00f, 1.00f, 0.00f);
            flashStrength   = sanitizeClamp(flashStrength, 0.00f, 1.00f, 0.75f);
            flashAttackMs   = sanitizeClamp(flashAttackMs, 10.0f, 300.0f, 40.0f);
            flashReleaseMs  = sanitizeClamp(flashReleaseMs, 200.0f, 4000.0f, 1200.0f);
            toggleFadeMs    = sanitizeClamp(toggleFadeMs, 0.0f, 600.0f, 150.0f);
        }
    };

    struct SPreset {
        const char* name;
        float       ceiling;
        float       aggressiveness;
        float       areaSensitivity;
        float       microContrast;
        bool        flashEnabled;
        float       flashStrength;
        float       flashAttackMs;
        float       flashReleaseMs;
    };

    inline constexpr std::array<SPreset, 3> PRESETS = {{
        {
            .name            = "gaming",
            .ceiling         = 0.80f,
            .aggressiveness  = 0.25f,
            .areaSensitivity = 0.60f,
            .microContrast   = 0.00f,
            .flashEnabled    = true,
            .flashStrength   = 0.85f,
            .flashAttackMs   = 30.0f,
            .flashReleaseMs  = 1100.0f,
        },
        {
            .name            = "balanced",
            .ceiling         = 0.68f,
            .aggressiveness  = 0.45f,
            .areaSensitivity = 0.50f,
            .microContrast   = 0.00f,
            .flashEnabled    = true,
            .flashStrength   = 0.75f,
            .flashAttackMs   = 40.0f,
            .flashReleaseMs  = 1200.0f,
        },
        {
            .name            = "heavy",
            .ceiling         = 0.52f,
            .aggressiveness  = 0.70f,
            .areaSensitivity = 0.40f,
            .microContrast   = 0.00f,
            .flashEnabled    = true,
            .flashStrength   = 0.85f,
            .flashAttackMs   = 35.0f,
            .flashReleaseMs  = 1500.0f,
        },
    }};

    inline bool applyPreset(SParams& params, std::string_view name) {
        for (const auto& p : PRESETS) {
            if (name == p.name) {
                params.preset          = p.name;
                params.ceiling         = p.ceiling;
                params.aggressiveness  = p.aggressiveness;
                params.areaSensitivity = p.areaSensitivity;
                params.microContrast   = p.microContrast;
                params.flashEnabled    = p.flashEnabled;
                params.flashStrength   = p.flashStrength;
                params.flashAttackMs   = p.flashAttackMs;
                params.flashReleaseMs  = p.flashReleaseMs;
                params.clamp();
                return true;
            }
        }
        return false;
    }

    inline std::string nextPresetName(std::string_view current, int delta = 1) {
        int idx = 1; // default balanced
        for (int i = 0; i < static_cast<int>(PRESETS.size()); ++i) {
            if (current == PRESETS[i].name) {
                idx = i;
                break;
            }
        }
        const int n    = static_cast<int>(PRESETS.size());
        const int next = ((idx + delta) % n + n) % n;
        return PRESETS[next].name;
    }

    struct STelemetry {
        float       effectiveMix  = 0.0f;
        float       globalApl     = 0.0f;
        float       peakFlash     = 0.0f;
        float       avgReduction  = 0.0f;
        int         activeMonitor = 0;
        uint64_t    stageHits     = 0;
        uint64_t    passDraws     = 0;
        uint64_t    execCompleted = 0;
        uint32_t    lastGlError   = 0;
        std::string lastBail      = "none";
    };

} // namespace Kiwi
