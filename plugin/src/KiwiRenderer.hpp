#pragma once

#include "KiwiConfig.hpp"

#include <GLES3/gl32.h>
#include <chrono>
#include <unordered_map>

#include <hyprland/src/SharedDefs.hpp>
#include <hyprland/src/desktop/DesktopTypes.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/render/Context.hpp>
#include <hyprland/src/render/pass/PassElement.hpp>

namespace Kiwi {

    class CKiwisRenderer;

    class CKiwiPassElement : public IPassElement {
      public:
        explicit CKiwiPassElement(CKiwisRenderer* renderer);
        ~CKiwiPassElement() override = default;

        std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override;
        bool                          needsLiveBlur(Render::CRenderContext& ctx) override { return false; }
        bool                          needsPrecomputeBlur(Render::CRenderContext& ctx) override { return false; }
        bool                          undiscardable(Render::CRenderContext& ctx) override { return true; }
        bool                          requiresFullDamage(Render::CRenderContext& ctx) override { return true; }
        const char*                   passName() override { return "CKiwiPassElement"; }
        ePassElementType              type() override { return EK_CUSTOM; }

      private:
        CKiwisRenderer* m_renderer = nullptr;
    };

    class CKiwisRenderer {
      public:
        CKiwisRenderer() = default;
        ~CKiwisRenderer();

        CKiwisRenderer(const CKiwisRenderer&)            = delete;
        CKiwisRenderer& operator=(const CKiwisRenderer&) = delete;

        SParams&       params() { return m_params; }
        const SParams& params() const { return m_params; }

        bool           isVisuallyActive() const;
        float          effectiveMix() const { return m_currentMix; }

        // Called on user/config changes to start smooth toggle fade & schedule damage.
        void onParamsChanged(bool resetTemporal = false);
        void requestTelemetry();
        STelemetry telemetry() const { return m_telemetry; }

        // Called from Event::bus() hooks.
        void onRenderPre(PHLMONITOR mon);
        void onRenderStage(const Event::SRenderStageEvent& ev);
        void onMonitorRemoved(PHLMONITOR mon);

        // Executes the 3-pass pipeline inside CKiwiPassElement::draw().
        void executePass(Render::CRenderContext& ctx);

        // Destroys all GL resources cleanly (must be called while EGL context is current or on unload).
        void shutdown();

        std::string lastShaderError() const { return m_progs.lastError; }

      private:
        struct SFBO {
            GLuint fbo    = 0;
            GLuint tex    = 0;
            int    width  = 0;
            int    height = 0;
            GLenum internalFormat = 0;

            void destroy();
            bool ensure(int w, int h, GLenum internalFmt, GLenum format, GLenum type, GLint filter);
        };

        struct SMonitorState {
            int  width  = 0;
            int  height = 0;
            bool fp16   = false;

            // Full-res captured copy of currentFB (works for both renderbuffer & texture FBOs)
            SFBO capture;

            // Multi-scale (mean_L, mean_L^2) variance pyramid
            SFBO pyrQuarter; // 1/4 res
            SFBO pyrLocal;   // 1/16 res (tight local neighborhood for micro-contrast)
            SFBO pyrBroad;   // 1/64 res (broad region for floater/area detection)
            SFBO pyrGrid;    // 16x16 grid
            SFBO pyr4x4;     // 4x4 intermediate
            SFBO pyrGlobal;  // 1x1 global APL + variance

            // Temporal ping-pong state:
            //  - tempState[2]  (16x16): .r = adapted tile L, .g = flashSuppress
            //  - tempGlobal[2] (1x1):   .r = smoothly adapted global screen light energy (APL)
            SFBO tempState[2];
            SFBO tempGlobal[2];
            int  tempReadIdx    = 0;
            bool historyValid   = false;

            std::chrono::steady_clock::time_point lastFrameTime   = {};
            std::chrono::steady_clock::time_point settleUntil     = {};
            bool                                  selfScheduled   = false;
            bool                                  needsCleanFrame = false;

            void destroy();
            bool ensure(int w, int h, bool wantFP16);
        };

        struct SPrograms {
            bool        initialized = false;
            bool        failed      = false;
            std::string lastError;
            GLuint      emptyVAO    = 0;

            GLuint lumSeed    = 0;
            GLuint downsample = 0;
            GLuint temporal   = 0;
            GLuint composite  = 0;

            // Cached uniform locations
            struct {
                GLint srcTex       = -1;
                GLint texelSize    = -1;
                GLint transferMode = -1;
                GLint refWhite     = -1;
            } uSeed;

            struct {
                GLint srcTex    = -1;
                GLint texelSize = -1;
            } uDown;

            struct {
                GLint currGridTex   = -1;
                GLint prevTempTex   = -1;
                GLint dt            = -1;
                GLint attackSec     = -1;
                GLint releaseSec    = -1;
                GLint flashStrength = -1;
                GLint flashEnabled  = -1;
                GLint resetHistory  = -1;
            } uTemp;

            struct {
                GLint srcTex          = -1;
                GLint localTex        = -1;
                GLint gridTex         = -1;
                GLint globalTex       = -1;
                GLint temporalTex     = -1;
                GLint transferMode    = -1;
                GLint refWhite        = -1;
                GLint mix             = -1;
                GLint ceiling         = -1;
                GLint aggressiveness  = -1;
                GLint areaSensitivity = -1;
                GLint microContrast   = -1;
                GLint flashEnabled    = -1;
            } uComp;

            bool init();
            void destroy();
        };

        static GLuint compileShader(GLenum type, const char* src, std::string& errOut);
        static GLuint linkProgram(GLuint vert, const char* fragSrc, std::string& errOut);

        void updateToggleFade();
        void damageAllMonitors();
        void sampleTelemetryIfActive(SMonitorState& ms);

        SParams                               m_params;
        SPrograms                             m_progs;
        std::unordered_map<MONITORID, SMonitorState> m_monitors;

        // Smooth toggle fade state
        float                                 m_currentMix   = 0.0f;
        float                                 m_fadeStartMix = 0.0f;
        float                                 m_fadeTarget   = 0.0f;
        std::chrono::steady_clock::time_point m_fadeStart    = {};
        bool                                  m_fading       = false;

        // On-demand telemetry (zero glReadPixels stalls unless recently queried)
        STelemetry                            m_telemetry;
        std::chrono::steady_clock::time_point m_lastTelemetryQuery = {};
        std::chrono::steady_clock::time_point m_lastTelemetryRead  = {};
    };

} // namespace Kiwi
