#include "KiwiRenderer.hpp"
#include "KiwiShaders.hpp"

#include <algorithm>
#include <cmath>
#include <vector>

#include <hyprland/src/debug/log/Logger.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/gl/GLFramebuffer.hpp>
#include <hyprland/src/state/MonitorState.hpp>

namespace Kiwi {

    namespace {
        float smoothstepCubic(float t) {
            t = std::clamp(t, 0.0f, 1.0f);
            return t * t * (3.0f - 2.0f * t);
        }

        float srgbToLinearScalar(float s) {
            const float c = std::max(s, 0.0f);
            return (c <= 0.04045f) ? (c / 12.92f) : std::pow((c + 0.055f) / 1.055f, 2.4f);
        }

        float linearToSrgbScalar(float l) {
            const float c = std::max(l, 0.0f);
            return (c <= 0.0031308f) ? (c * 12.92f) : (1.055f * std::pow(c, 1.0f / 2.4f) - 0.055f);
        }

        eTransferMode detectTransferMode(const SP<Render::IFramebuffer>& fb) {
            if (!fb)
                return eTransferMode::SRGB;
            auto desc = fb->imageDescription();
            if (!desc || desc.expired())
                return eTransferMode::SRGB;
            const auto tf = desc->value().transferFunction;
            if (tf == NColorManagement::CM_TRANSFER_FUNCTION_LINEAR || tf == NColorManagement::CM_TRANSFER_FUNCTION_EXT_LINEAR)
                return eTransferMode::EXT_LINEAR;
            return eTransferMode::SRGB;
        }
    } // namespace

    // -------------------------------------------------------------------------
    // CKiwiPassElement
    // -------------------------------------------------------------------------

    CKiwiPassElement::CKiwiPassElement(CKiwisRenderer* renderer) : m_renderer(renderer) {}

    std::vector<UP<IPassElement>> CKiwiPassElement::draw(Render::CRenderContext& ctx) {
        if (m_renderer)
            m_renderer->executePass(ctx);
        return {};
    }

    // -------------------------------------------------------------------------
    // SFBO
    // -------------------------------------------------------------------------

    void CKiwisRenderer::SFBO::destroy() {
        if (fbo != 0) {
            if (g_pHyprRenderer && g_pHyprRenderer->type() == Render::IHyprRenderer::RT_GL) {
                auto gl = g_pHyprRenderer->glBackend();
                if (gl && !gl.expired())
                    gl->onFramebufferDeleted(fbo);
            }
            glDeleteFramebuffers(1, &fbo);
            fbo = 0;
        }
        if (tex != 0) {
            glDeleteTextures(1, &tex);
            tex = 0;
        }
        width          = 0;
        height         = 0;
        internalFormat = 0;
    }

    bool CKiwisRenderer::SFBO::ensure(int w, int h, GLenum internalFmt, GLenum format, GLenum type, GLint filter) {
        w = std::max(1, w);
        h = std::max(1, h);

        if (fbo != 0 && tex != 0 && width == w && height == h && internalFormat == internalFmt)
            return true;

        destroy();

        glGenTextures(1, &tex);
        glBindTexture(GL_TEXTURE_2D, tex);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, filter);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, filter);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        glTexImage2D(GL_TEXTURE_2D, 0, static_cast<GLint>(internalFmt), w, h, 0, format, type, nullptr);

        glGenFramebuffers(1, &fbo);
        auto gl = (g_pHyprRenderer && g_pHyprRenderer->type() == Render::IHyprRenderer::RT_GL)
            ? g_pHyprRenderer->glBackend()
            : WP<Render::GL::CHyprOpenGLImpl>{};
        if (gl && !gl.expired())
            gl->bindFramebuffer(GL_FRAMEBUFFER, fbo);
        else
            glBindFramebuffer(GL_FRAMEBUFFER, fbo);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex, 0);

        const GLenum status = glCheckFramebufferStatus(GL_FRAMEBUFFER);
        if (status != GL_FRAMEBUFFER_COMPLETE) {
            LOG(Log::ERR, "[kiwi] FBO incomplete (status=0x{:x}, fmt=0x{:x}, {}x{})", status, internalFmt, w, h);
            destroy();
            return false;
        }

        width          = w;
        height         = h;
        internalFormat = internalFmt;
        return true;
    }

    // -------------------------------------------------------------------------
    // SMonitorState
    // -------------------------------------------------------------------------

    void CKiwisRenderer::SMonitorState::destroy() {
        capture.destroy();
        pyrQuarter.destroy();
        pyrLocal.destroy();
        pyrBroad.destroy();
        pyrGrid.destroy();
        pyr4x4.destroy();
        pyrGlobal.destroy();
        tempState[0].destroy();
        tempState[1].destroy();
        tempGlobal[0].destroy();
        tempGlobal[1].destroy();
        width        = 0;
        height       = 0;
        historyValid = false;
    }

    bool CKiwisRenderer::SMonitorState::ensure(int w, int h, bool wantFP16) {
        if (w <= 0 || h <= 0)
            return false;
        if (width == w && height == h && fp16 == wantFP16 && capture.fbo != 0)
            return true;

        destroy();

        auto tryAlloc = [&](bool useFP16) -> bool {
            const GLenum capInt  = useFP16 ? GL_RGBA16F : GL_RGBA8;
            const GLenum capType = useFP16 ? GL_HALF_FLOAT : GL_UNSIGNED_BYTE;
            const GLenum rgInt   = useFP16 ? GL_RG16F : GL_RG8;
            const GLenum rgType  = useFP16 ? GL_HALF_FLOAT : GL_UNSIGNED_BYTE;

            const int w4  = std::max(16, (w + 3) / 4);
            const int h4  = std::max(16, (h + 3) / 4);
            const int w16 = std::max(16, (w + 15) / 16);
            const int h16 = std::max(16, (h + 15) / 16);
            const int w64 = std::max(16, (w + 63) / 64);
            const int h64 = std::max(16, (h + 63) / 64);

            if (!capture.ensure(w, h, capInt, GL_RGBA, capType, GL_LINEAR))
                return false;
            if (!pyrQuarter.ensure(w4, h4, rgInt, GL_RG, rgType, GL_LINEAR))
                return false;
            if (!pyrLocal.ensure(w16, h16, rgInt, GL_RG, rgType, GL_LINEAR))
                return false;
            if (!pyrBroad.ensure(w64, h64, rgInt, GL_RG, rgType, GL_LINEAR))
                return false;
            if (!pyrGrid.ensure(16, 16, rgInt, GL_RG, rgType, GL_LINEAR))
                return false;
            if (!pyr4x4.ensure(4, 4, rgInt, GL_RG, rgType, GL_LINEAR))
                return false;
            if (!pyrGlobal.ensure(1, 1, capInt, GL_RGBA, capType, GL_NEAREST))
                return false;
            if (!tempState[0].ensure(16, 16, capInt, GL_RGBA, capType, GL_LINEAR))
                return false;
            if (!tempState[1].ensure(16, 16, capInt, GL_RGBA, capType, GL_LINEAR))
                return false;
            if (!tempGlobal[0].ensure(1, 1, capInt, GL_RGBA, capType, GL_NEAREST))
                return false;
            if (!tempGlobal[1].ensure(1, 1, capInt, GL_RGBA, capType, GL_NEAREST))
                return false;
            return true;
        };

        bool ok = false;
        if (wantFP16) {
            ok = tryAlloc(true);
            if (!ok) {
                LOG(Log::WARN, "[kiwi] FP16 FBO allocation failed, falling back to 8-bit");
                destroy();
                wantFP16 = false;
            }
        }
        if (!ok)
            ok = tryAlloc(false);

        if (!ok) {
            destroy();
            return false;
        }

        width        = w;
        height       = h;
        fp16         = wantFP16;
        tempReadIdx  = 0;
        historyValid = false;
        return true;
    }

    // -------------------------------------------------------------------------
    // SPrograms
    // -------------------------------------------------------------------------

    GLuint CKiwisRenderer::compileShader(GLenum type, const char* src, std::string& errOut) {
        GLuint sh = glCreateShader(type);
        glShaderSource(sh, 1, &src, nullptr);
        glCompileShader(sh);

        GLint ok = GL_FALSE;
        glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
        if (ok != GL_TRUE) {
            GLint len = 0;
            glGetShaderiv(sh, GL_INFO_LOG_LENGTH, &len);
            std::string log(static_cast<size_t>(std::max(1, len)), '\0');
            glGetShaderInfoLog(sh, len, nullptr, log.data());
            errOut = log;
            LOG(Log::ERR, "[kiwi] shader compile failed: {}", log);
            glDeleteShader(sh);
            return 0;
        }
        return sh;
    }

    GLuint CKiwisRenderer::linkProgram(GLuint vert, const char* fragSrc, std::string& errOut) {
        GLuint frag = compileShader(GL_FRAGMENT_SHADER, fragSrc, errOut);
        if (!frag)
            return 0;

        GLuint prog = glCreateProgram();
        glAttachShader(prog, vert);
        glAttachShader(prog, frag);
        glLinkProgram(prog);
        glDeleteShader(frag);

        GLint ok = GL_FALSE;
        glGetProgramiv(prog, GL_LINK_STATUS, &ok);
        if (ok != GL_TRUE) {
            GLint len = 0;
            glGetProgramiv(prog, GL_INFO_LOG_LENGTH, &len);
            std::string log(static_cast<size_t>(std::max(1, len)), '\0');
            glGetProgramInfoLog(prog, len, nullptr, log.data());
            errOut = log;
            LOG(Log::ERR, "[kiwi] shader link failed: {}", log);
            glDeleteProgram(prog);
            return 0;
        }
        return prog;
    }

    bool CKiwisRenderer::SPrograms::init() {
        if (initialized)
            return true;
        if (failed)
            return false;

        GLuint vert = compileShader(GL_VERTEX_SHADER, Shaders::FULLSCREEN_VERT, lastError);
        if (!vert) {
            failed = true;
            return false;
        }

        lumSeed    = linkProgram(vert, Shaders::LUM_SEED_FRAG, lastError);
        downsample = linkProgram(vert, Shaders::DOWNSAMPLE_FRAG, lastError);
        temporal   = linkProgram(vert, Shaders::TEMPORAL_FRAG, lastError);
        composite  = linkProgram(vert, Shaders::COMPOSITE_FRAG, lastError);
        glDeleteShader(vert);

        if (!lumSeed || !downsample || !temporal || !composite) {
            destroy();
            failed = true;
            return false;
        }

        glGenVertexArrays(1, &emptyVAO);

        uSeed.srcTex       = glGetUniformLocation(lumSeed, "u_srcTex");
        uSeed.texelSize    = glGetUniformLocation(lumSeed, "u_texelSize");
        uSeed.transferMode = glGetUniformLocation(lumSeed, "u_transferMode");
        uSeed.refWhite     = glGetUniformLocation(lumSeed, "u_refWhite");

        uDown.srcTex    = glGetUniformLocation(downsample, "u_srcTex");
        uDown.texelSize = glGetUniformLocation(downsample, "u_texelSize");

        uTemp.currGridTex   = glGetUniformLocation(temporal, "u_currGridTex");
        uTemp.prevTempTex   = glGetUniformLocation(temporal, "u_prevTempTex");
        uTemp.dt            = glGetUniformLocation(temporal, "u_dt");
        uTemp.attackSec     = glGetUniformLocation(temporal, "u_attackSec");
        uTemp.releaseSec    = glGetUniformLocation(temporal, "u_releaseSec");
        uTemp.flashStrength = glGetUniformLocation(temporal, "u_flashStrength");
        uTemp.flashEnabled  = glGetUniformLocation(temporal, "u_flashEnabled");
        uTemp.resetHistory  = glGetUniformLocation(temporal, "u_resetHistory");

        uComp.srcTex          = glGetUniformLocation(composite, "u_srcTex");
        uComp.localTex        = glGetUniformLocation(composite, "u_localTex");
        uComp.gridTex         = glGetUniformLocation(composite, "u_gridTex");
        uComp.globalTex       = glGetUniformLocation(composite, "u_globalTex");
        uComp.temporalTex     = glGetUniformLocation(composite, "u_temporalTex");
        uComp.transferMode    = glGetUniformLocation(composite, "u_transferMode");
        uComp.refWhite        = glGetUniformLocation(composite, "u_refWhite");
        uComp.mix             = glGetUniformLocation(composite, "u_mix");
        uComp.ceiling         = glGetUniformLocation(composite, "u_ceiling");
        uComp.aggressiveness  = glGetUniformLocation(composite, "u_aggressiveness");
        uComp.areaSensitivity = glGetUniformLocation(composite, "u_areaSensitivity");
        uComp.microContrast   = glGetUniformLocation(composite, "u_microContrast");
        uComp.flashEnabled    = glGetUniformLocation(composite, "u_flashEnabled");

        initialized = true;
        LOG(Log::DEBUG, "[kiwi] shaders compiled and linked successfully");
        return true;
    }

    void CKiwisRenderer::SPrograms::destroy() {
        if (lumSeed)
            glDeleteProgram(lumSeed);
        if (downsample)
            glDeleteProgram(downsample);
        if (temporal)
            glDeleteProgram(temporal);
        if (composite)
            glDeleteProgram(composite);
        if (emptyVAO)
            glDeleteVertexArrays(1, &emptyVAO);
        lumSeed     = 0;
        downsample  = 0;
        temporal    = 0;
        composite   = 0;
        emptyVAO    = 0;
        initialized = false;
    }

    // -------------------------------------------------------------------------
    // CKiwisRenderer
    // -------------------------------------------------------------------------

    CKiwisRenderer::~CKiwisRenderer() {
        shutdown();
    }

    void CKiwisRenderer::shutdown() {
        if (m_monitors.empty() && !m_progs.initialized)
            return;

        if (g_pHyprRenderer && g_pHyprRenderer->type() == Render::IHyprRenderer::RT_GL) {
            auto gl = g_pHyprRenderer->glBackend();
            if (gl && !gl.expired())
                gl->makeEGLCurrent();
        }
        for (auto& [id, st] : m_monitors)
            st.destroy();
        m_monitors.clear();
        m_progs.destroy();
    }

    bool CKiwisRenderer::isVisuallyActive() const {
        return m_params.enabled || m_fading || m_currentMix > 0.001f;
    }

    void CKiwisRenderer::updateToggleFade() {
        const float target = m_params.enabled ? 1.0f : 0.0f;
        if (!m_fading) {
            m_currentMix = target;
            return;
        }

        const auto  now       = std::chrono::steady_clock::now();
        const float elapsedMs = std::chrono::duration<float, std::milli>(now - m_fadeStart).count();
        if (m_params.toggleFadeMs <= 1.0f || elapsedMs >= m_params.toggleFadeMs) {
            m_currentMix = m_fadeTarget;
            m_fading     = false;
        } else {
            const float t = smoothstepCubic(elapsedMs / m_params.toggleFadeMs);
            m_currentMix  = m_fadeStartMix + (m_fadeTarget - m_fadeStartMix) * t;
        }
        m_telemetry.effectiveMix = m_currentMix;
    }

    void CKiwisRenderer::damageAllMonitors() {
        if (!g_pHyprRenderer || !State::monitorState())
            return;
        for (const auto& mon : State::monitorState()->monitors()) {
            if (!mon || !mon->m_enabled)
                continue;
            g_pHyprRenderer->damageMonitor(mon);
            mon->scheduleFrame();
        }
    }

    void CKiwisRenderer::onParamsChanged(bool resetTemporal) {
        m_params.clamp();

        const float desiredTarget = m_params.enabled ? 1.0f : 0.0f;
        if (std::abs(desiredTarget - m_fadeTarget) > 0.001f || (!m_fading && std::abs(desiredTarget - m_currentMix) > 0.001f)) {
            m_fadeStartMix = m_currentMix;
            m_fadeTarget   = desiredTarget;
            m_fadeStart    = std::chrono::steady_clock::now();
            m_fading       = (m_params.toggleFadeMs > 1.0f);
            if (!m_fading)
                m_currentMix = desiredTarget;
        }

        if (resetTemporal) {
            for (auto& [id, st] : m_monitors)
                st.historyValid = false;
        }

        m_telemetry.effectiveMix = m_currentMix;
        damageAllMonitors();
    }

    void CKiwisRenderer::requestTelemetry() {
        m_lastTelemetryQuery = std::chrono::steady_clock::now();
    }

    void CKiwisRenderer::onMonitorRemoved(PHLMONITOR mon) {
        if (!mon)
            return;
        auto it = m_monitors.find(mon->m_id);
        if (it == m_monitors.end())
            return;

        if (g_pHyprRenderer && g_pHyprRenderer->type() == Render::IHyprRenderer::RT_GL) {
            auto gl = g_pHyprRenderer->glBackend();
            if (gl && !gl.expired())
                gl->makeEGLCurrent();
        }
        it->second.destroy();
        m_monitors.erase(it);
    }

    void CKiwisRenderer::onRenderPre(PHLMONITOR mon) {
        if (!mon)
            return;

        updateToggleFade();
        if (!isVisuallyActive())
            return;

        // Ensure the entire monitor framebuffer is freshly rendered on frames where
        // Kiwi runs so multi-scale APL & triple-buffered swapchains never have stale tiles.
        // Because render.pre only fires when a frame is already scheduled, idle GPU cost stays 0%.
        mon->m_forceFullFrames = std::max(mon->m_forceFullFrames, 1);
    }

    void CKiwisRenderer::onRenderStage(const Event::SRenderStageEvent& ev) {
        if (ev.stage != RENDER_LAST_MOMENT || !ev.context.has_value())
            return;

        updateToggleFade();
        if (!isVisuallyActive())
            return;

        m_telemetry.stageHits++;

        Render::CRenderContext& ctx = ev.context->get();
        // Never dim screenshots, screen recordings, or window snapshots.
        if (ctx.m_mode != Render::RENDER_MODE_NORMAL || ctx.m_renderingCapture || ctx.m_renderingSnapshot) {
            m_telemetry.lastBail = "non_normal_mode";
            return;
        }
        if (!g_pHyprRenderer || g_pHyprRenderer->type() != Render::IHyprRenderer::RT_GL) {
            m_telemetry.lastBail = "not_gl";
            return;
        }

        Render::IHyprRenderer::addPassElement(ctx, makeUnique<CKiwiPassElement>(this));
    }

    void CKiwisRenderer::sampleTelemetryIfActive(SMonitorState& ms) {
        const auto now = std::chrono::steady_clock::now();
        // Only perform the tiny 1x1 + 16x16 readback if someone queried `hyprctl kiwi`
        // within the last 3 seconds, throttled to ~5 Hz -> zero stalls during gaming.
        if (now - m_lastTelemetryQuery > std::chrono::seconds(3))
            return;
        if (now - m_lastTelemetryRead < std::chrono::milliseconds(180))
            return;
        m_lastTelemetryRead = now;

        // Read 1x1 temporally adapted global APL + global flash suppression
        float gPx[4] = {0, 0, 0, 0};
        auto gl = g_pHyprRenderer->glBackend();
        gl->bindFramebuffer(GL_READ_FRAMEBUFFER, ms.tempGlobal[ms.tempReadIdx].fbo);
        if (ms.fp16) {
            glReadPixels(0, 0, 1, 1, GL_RGBA, GL_FLOAT, gPx);
        } else {
            uint8_t px[4] = {0, 0, 0, 0};
            glReadPixels(0, 0, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, px);
            gPx[0] = static_cast<float>(px[0]) / 255.0f;
            gPx[1] = static_cast<float>(px[1]) / 255.0f;
        }
        const float apl       = std::clamp(gPx[0], 0.0f, 4.0f);
        const float peakFlash = m_params.flashEnabled ? std::clamp(gPx[1], 0.0f, 1.0f) : 0.0f;

        // Compute effective peak linear light reduction for UI feedback
        const float energyStart = 0.36f + (0.16f - 0.36f) * m_params.aggressiveness;
        const float energyFull  = energyStart + 0.30f;
        const float t           = std::clamp((apl - energyStart) / std::max(0.01f, energyFull - energyStart), 0.0f, 1.0f);
        const float energyGate  = t * t * (3.0f - 2.0f * t);
        const float steadyCap   = 1.0f + (m_params.ceiling - 1.0f) * energyGate;
        const float flashCap    = std::clamp(1.0f - peakFlash * 0.58f, 0.25f, 1.0f);
        const float effCeilP    = std::clamp(std::min(steadyCap, flashCap), 0.20f, 1.0f);
        const float peakLinOut  = srgbToLinearScalar(effCeilP);
        const float estReduction = std::clamp((1.0f - peakLinOut) * m_currentMix, 0.0f, 1.0f);

        m_telemetry.effectiveMix = m_currentMix;
        m_telemetry.globalApl    = apl;
        m_telemetry.peakFlash    = std::clamp(peakFlash, 0.0f, 1.0f);
        m_telemetry.avgReduction = estReduction;
    }

    void CKiwisRenderer::executePass(Render::CRenderContext& ctx) {
        m_telemetry.passDraws++;
        updateToggleFade();
        if (m_currentMix <= 0.001f) {
            m_telemetry.lastBail = "mix_zero";
            return;
        }

        if (!g_pHyprRenderer || g_pHyprRenderer->type() != Render::IHyprRenderer::RT_GL) {
            m_telemetry.lastBail = "not_gl_exec";
            return;
        }

        auto gl    = g_pHyprRenderer->glBackend();
        auto mon   = ctx.m_data.pMonitor;
        auto curFB = ctx.m_data.currentFB;
        if (!gl || gl.expired() || !mon || mon.expired() || !curFB) {
            m_telemetry.lastBail = !curFB ? "null_curFB" : "null_gl_or_mon";
            return;
        }

        auto* glCurFB = dynamic_cast<Render::GL::CGLFramebuffer*>(curFB.get());
        if (!glCurFB) {
            m_telemetry.lastBail = "dyncast_CGLFramebuffer_failed";
            return;
        }
        const GLuint targetFBID = glCurFB->getFBID();
        const int    W          = static_cast<int>(std::round(curFB->m_size.x > 0 ? curFB->m_size.x : ctx.m_data.fbSize.x));
        const int    H          = static_cast<int>(std::round(curFB->m_size.y > 0 ? curFB->m_size.y : ctx.m_data.fbSize.y));
        if (W <= 0 || H <= 0) {
            m_telemetry.lastBail = "zero_size";
            return;
        }

        if (!m_progs.init()) {
            m_telemetry.lastBail = "shader_init_failed: " + m_progs.lastError;
            return;
        }

        // Save Hyprland's GL state thoroughly so nothing leaks into subsequent draws.
        Render::GL::CFramebufferBindingGuard fbGuard(gl);

        GLint prevProg = 0;
        GLint prevVAO  = 0;
        GLint prevActiveTex = GL_TEXTURE0;
        std::array<GLint, 5> prevTex2D = {0, 0, 0, 0, 0};
        GLint     prevScissorBox[4] = {0, 0, 0, 0};
        GLboolean prevColorMask[4]  = {GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE};

        glGetIntegerv(GL_CURRENT_PROGRAM, &prevProg);
        glGetIntegerv(GL_VERTEX_ARRAY_BINDING, &prevVAO);
        glGetIntegerv(GL_ACTIVE_TEXTURE, &prevActiveTex);
        for (int i = 0; i < 5; ++i) {
            gl->setActiveTexture(GL_TEXTURE0 + i);
            glGetIntegerv(GL_TEXTURE_BINDING_2D, &prevTex2D[i]);
        }

        const bool prevBlend   = gl->blendEnabled();
        const bool prevScissor = glIsEnabled(GL_SCISSOR_TEST) == GL_TRUE;
        const bool prevStencil = glIsEnabled(GL_STENCIL_TEST) == GL_TRUE;
        const bool prevCull    = glIsEnabled(GL_CULL_FACE) == GL_TRUE;
        const bool prevDepth   = glIsEnabled(GL_DEPTH_TEST) == GL_TRUE;
        glGetBooleanv(GL_COLOR_WRITEMASK, prevColorMask);
        if (prevScissor)
            glGetIntegerv(GL_SCISSOR_BOX, prevScissorBox);

        gl->blend(false);
        gl->disableScissor();
        if (prevStencil)
            gl->setCapStatus(GL_STENCIL_TEST, false);
        if (prevCull)
            glDisable(GL_CULL_FACE);
        if (prevDepth)
            glDisable(GL_DEPTH_TEST);
        glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);

        auto restoreState = [&]() {
            for (int i = 0; i < 5; ++i) {
                gl->setActiveTexture(GL_TEXTURE0 + i);
                glBindTexture(GL_TEXTURE_2D, static_cast<GLuint>(prevTex2D[i]));
            }
            gl->setActiveTexture(static_cast<GLenum>(prevActiveTex));
            glBindVertexArray(static_cast<GLuint>(prevVAO));
            glUseProgram(static_cast<GLuint>(prevProg));
            gl->blend(prevBlend);
            if (prevScissor) {
                gl->setCapStatus(GL_SCISSOR_TEST, true);
                glScissor(prevScissorBox[0], prevScissorBox[1], prevScissorBox[2], prevScissorBox[3]);
            }
            if (prevStencil)
                gl->setCapStatus(GL_STENCIL_TEST, true);
            if (prevCull)
                glEnable(GL_CULL_FACE);
            if (prevDepth)
                glEnable(GL_DEPTH_TEST);
            glColorMask(prevColorMask[0], prevColorMask[1], prevColorMask[2], prevColorMask[3]);
        };

        // Ensure per-monitor FBO pyramid & temporal state
        auto& ms = m_monitors[mon->m_id];
        if (!ms.ensure(W, H, gl->fp16Supported())) {
            m_telemetry.lastBail = "fbo_ensure_failed";
            restoreState();
            return;
        }

        // Frame delta time for temporal envelope
        const auto now = std::chrono::steady_clock::now();
        float      dt  = 1.0f / std::max(30.0f, mon->m_refreshRate);
        if (ms.historyValid && ms.lastFrameTime.time_since_epoch().count() > 0) {
            dt = std::chrono::duration<float>(now - ms.lastFrameTime).count();
            dt = std::clamp(dt, 0.001f, 0.25f);
        }
        ms.lastFrameTime = now;

        const eTransferMode transferMode = detectTransferMode(curFB);
        const float         refWhite     = 1.0f;

        glBindVertexArray(m_progs.emptyVAO);

        // ---------------------------------------------------------------------
        // Step 0: Blit currentFB -> ms.capture (safe for renderbuffer & texture FBOs)
        // ---------------------------------------------------------------------
        gl->bindFramebuffer(GL_READ_FRAMEBUFFER, targetFBID);
        gl->bindFramebuffer(GL_DRAW_FRAMEBUFFER, ms.capture.fbo);
        glBlitFramebuffer(0, 0, W, H, 0, 0, W, H, GL_COLOR_BUFFER_BIT, GL_NEAREST);

        // ---------------------------------------------------------------------
        // Pass 1a: Luminance + variance seed (full -> 1/4)
        // ---------------------------------------------------------------------
        gl->bindFramebuffer(GL_FRAMEBUFFER, ms.pyrQuarter.fbo);
        gl->setViewport(0, 0, ms.pyrQuarter.width, ms.pyrQuarter.height);
        glUseProgram(m_progs.lumSeed);
        gl->setActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, ms.capture.tex);
        glUniform1i(m_progs.uSeed.srcTex, 0);
        glUniform2f(m_progs.uSeed.texelSize, 1.0f / static_cast<float>(W), 1.0f / static_cast<float>(H));
        glUniform1i(m_progs.uSeed.transferMode, static_cast<int>(transferMode));
        glUniform1f(m_progs.uSeed.refWhite, refWhite);
        glDrawArrays(GL_TRIANGLES, 0, 3);

        // ---------------------------------------------------------------------
        // Pass 1b: Hierarchical downsample pyramid
        //          quarter -> local (1/16) -> broad (1/64) -> grid (16x16) -> 4x4 -> 1x1
        // ---------------------------------------------------------------------
        glUseProgram(m_progs.downsample);
        glUniform1i(m_progs.uDown.srcTex, 0);

        auto runDownsample = [&](const SFBO& src, const SFBO& dst) {
            gl->bindFramebuffer(GL_FRAMEBUFFER, dst.fbo);
            gl->setViewport(0, 0, dst.width, dst.height);
            glBindTexture(GL_TEXTURE_2D, src.tex);
            glUniform2f(m_progs.uDown.texelSize, 1.0f / static_cast<float>(src.width), 1.0f / static_cast<float>(src.height));
            glDrawArrays(GL_TRIANGLES, 0, 3);
        };

        runDownsample(ms.pyrQuarter, ms.pyrLocal);
        runDownsample(ms.pyrLocal, ms.pyrBroad);
        runDownsample(ms.pyrBroad, ms.pyrGrid);
        runDownsample(ms.pyrGrid, ms.pyr4x4);
        runDownsample(ms.pyr4x4, ms.pyrGlobal);

        // ---------------------------------------------------------------------
        // Pass 2: Temporal flashbang & adaptation envelope (16x16 ping-pong)
        // ---------------------------------------------------------------------
        const int writeIdx = 1 - ms.tempReadIdx;
        gl->bindFramebuffer(GL_FRAMEBUFFER, ms.tempState[writeIdx].fbo);
        gl->setViewport(0, 0, 16, 16);
        glUseProgram(m_progs.temporal);

        gl->setActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, ms.pyrGrid.tex);
        gl->setActiveTexture(GL_TEXTURE1);
        glBindTexture(GL_TEXTURE_2D, ms.tempState[ms.tempReadIdx].tex);

        glUniform1i(m_progs.uTemp.currGridTex, 0);
        glUniform1i(m_progs.uTemp.prevTempTex, 1);
        glUniform1f(m_progs.uTemp.dt, dt);
        glUniform1f(m_progs.uTemp.attackSec, m_params.flashAttackMs / 1000.0f);
        glUniform1f(m_progs.uTemp.releaseSec, m_params.flashReleaseMs / 1000.0f);
        glUniform1f(m_progs.uTemp.flashStrength, m_params.flashStrength);
        glUniform1i(m_progs.uTemp.flashEnabled, m_params.flashEnabled ? 1 : 0);
        glUniform1i(m_progs.uTemp.resetHistory, ms.historyValid ? 0 : 1);
        glDrawArrays(GL_TRIANGLES, 0, 3);

        // Pass 2b: Smoothly adapted global screen light energy + screen-uniform
        // flashbang clamp (1x1 ping-pong).
        //  - .r smoothly fades Kiwi in (~150ms) as total screen light rises and
        //    gently fades out (~600ms) when returning to dark mode / videos.
        //  - .g clamps sudden full-screen brightness spikes on frame 1 without
        //    introducing any spatial blobs or video stains.
        gl->bindFramebuffer(GL_FRAMEBUFFER, ms.tempGlobal[writeIdx].fbo);
        gl->setViewport(0, 0, 1, 1);
        gl->setActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, ms.pyrGlobal.tex);
        gl->setActiveTexture(GL_TEXTURE1);
        glBindTexture(GL_TEXTURE_2D, ms.tempGlobal[ms.tempReadIdx].tex);
        glUniform1f(m_progs.uTemp.attackSec, 0.15f);
        glUniform1f(m_progs.uTemp.releaseSec, std::max(0.60f, m_params.flashReleaseMs / 1000.0f));
        glUniform1f(m_progs.uTemp.flashStrength, m_params.flashStrength);
        glUniform1i(m_progs.uTemp.flashEnabled, m_params.flashEnabled ? 1 : 0);
        glDrawArrays(GL_TRIANGLES, 0, 3);

        ms.tempReadIdx  = writeIdx;
        ms.historyValid = true;

        // Optional on-demand telemetry readback (only when recently queried via hyprctl)
        m_telemetry.activeMonitor = static_cast<int>(mon->m_id);
        sampleTelemetryIfActive(ms);

        // ---------------------------------------------------------------------
        // Pass 3: Final perceptual comfort composite back into targetFBID
        // ---------------------------------------------------------------------
        gl->bindFramebuffer(GL_FRAMEBUFFER, targetFBID);
        gl->setViewport(0, 0, W, H);
        glUseProgram(m_progs.composite);

        gl->setActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, ms.capture.tex);
        gl->setActiveTexture(GL_TEXTURE1);
        glBindTexture(GL_TEXTURE_2D, ms.pyrLocal.tex);
        gl->setActiveTexture(GL_TEXTURE2);
        glBindTexture(GL_TEXTURE_2D, ms.pyrGrid.tex);
        gl->setActiveTexture(GL_TEXTURE3);
        glBindTexture(GL_TEXTURE_2D, ms.tempGlobal[ms.tempReadIdx].tex);
        gl->setActiveTexture(GL_TEXTURE4);
        glBindTexture(GL_TEXTURE_2D, ms.tempState[ms.tempReadIdx].tex);

        glUniform1i(m_progs.uComp.srcTex, 0);
        glUniform1i(m_progs.uComp.localTex, 1);
        glUniform1i(m_progs.uComp.gridTex, 2);
        glUniform1i(m_progs.uComp.globalTex, 3);
        glUniform1i(m_progs.uComp.temporalTex, 4);
        glUniform1i(m_progs.uComp.transferMode, static_cast<int>(transferMode));
        glUniform1f(m_progs.uComp.refWhite, refWhite);
        glUniform1f(m_progs.uComp.mix, m_currentMix);
        glUniform1f(m_progs.uComp.ceiling, m_params.ceiling);
        glUniform1f(m_progs.uComp.aggressiveness, m_params.aggressiveness);
        glUniform1f(m_progs.uComp.areaSensitivity, m_params.areaSensitivity);
        glUniform1f(m_progs.uComp.microContrast, m_params.microContrast);
        glUniform1i(m_progs.uComp.flashEnabled, m_params.flashEnabled ? 1 : 0);

        glDrawArrays(GL_TRIANGLES, 0, 3);

        m_telemetry.execCompleted++;
        m_telemetry.lastBail    = "ok";
        m_telemetry.lastGlError = static_cast<uint32_t>(glGetError());

        // ---------------------------------------------------------------------
        // Restore GL state completely (CFramebufferBindingGuard restores FB & viewport)
        // ---------------------------------------------------------------------
        restoreState();

        // Smart frame scheduling:
        //  - While toggle-fading, keep scheduling frames so the fade is 100% smooth.
        //  - When an external repaint occurs, arm a release tail window so both the
        //    total-light-energy fade and flashbang envelope settle smoothly, then stop
        //    scheduling completely so idle GPU cost drops to 0%.
        if (!ms.selfScheduled) {
            const float tailBase = (m_params.flashEnabled && m_params.flashStrength > 0.001f)
                ? std::max(750.0f, m_params.flashReleaseMs * 1.15f)
                : 750.0f;
            const int tailMs = static_cast<int>(std::clamp(tailBase, 250.0f, 3500.0f));
            ms.settleUntil   = now + std::chrono::milliseconds(tailMs);
        }

        if (m_fading || now < ms.settleUntil) {
            ms.selfScheduled = true;
            mon->scheduleFrame();
        } else {
            ms.selfScheduled = false;
        }
    }

} // namespace Kiwi
