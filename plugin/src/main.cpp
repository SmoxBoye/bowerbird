#include "KiwiConfig.hpp"
#include "KiwiRenderer.hpp"

#include <algorithm>
#include <cctype>
#include <cmath>
#include <format>
#include <sstream>
#include <string>

#include <hyprland/src/config/values/types/BoolValue.hpp>
#include <hyprland/src/config/values/types/FloatValue.hpp>
#include <hyprland/src/config/values/types/StringValue.hpp>
#include <hyprland/src/debug/log/Logger.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>

namespace {

    HANDLE                                    g_pHandle = nullptr;
    UP<Kiwi::CKiwisRenderer>                  g_pKiwi;
    bool                                      g_userToggledRuntime = false;
    bool                                      g_userModifiedParams = false;

    // Config value handles (registered via V2 API)
    SP<Config::Values::CBoolValue>            g_cfgEnabled;
    SP<Config::Values::CStringValue>          g_cfgPreset;
    SP<Config::Values::CFloatValue>           g_cfgCeiling;
    SP<Config::Values::CFloatValue>           g_cfgAggressiveness;
    SP<Config::Values::CFloatValue>           g_cfgAreaSensitivity;
    SP<Config::Values::CFloatValue>           g_cfgMicroContrast;
    SP<Config::Values::CBoolValue>            g_cfgFlashEnabled;
    SP<Config::Values::CFloatValue>           g_cfgFlashStrength;
    SP<Config::Values::CFloatValue>           g_cfgFlashAttackMs;
    SP<Config::Values::CFloatValue>           g_cfgFlashReleaseMs;
    SP<Config::Values::CFloatValue>           g_cfgToggleFadeMs;

    // Event listeners & hyprctl command
    CHyprSignalListener                       g_listenRenderPre;
    CHyprSignalListener                       g_listenRenderStage;
    CHyprSignalListener                       g_listenMonitorRemoved;
    CHyprSignalListener                       g_listenMonitorDestroy;
    CHyprSignalListener                       g_listenConfigReloaded;
    SP<IPC::Socket1::SCommand>                g_hyprctlCmd;

    // Direct-scanout block hooks so fullscreen games always route through Kiwi when active
    CFunctionHook*                            g_hookIsDSBlocked = nullptr;
    CFunctionHook*                            g_hookCanFastDS   = nullptr;

    using TIsDSBlockedFn = uint16_t (*)(void*, bool);
    using TCanFastDSFn   = bool (*)(const void*);

    uint16_t hkIsDSBlocked(void* thisptr, bool full) {
        uint16_t res = 0;
        if (g_hookIsDSBlocked && g_hookIsDSBlocked->m_original)
            res = reinterpret_cast<TIsDSBlockedFn>(g_hookIsDSBlocked->m_original)(thisptr, full);
        if (g_pKiwi && g_pKiwi->isVisuallyActive())
            res |= Monitor::CMonitor::DS_BLOCK_USER;
        return res;
    }

    bool hkCanFastDS(const void* thisptr) {
        if (g_pKiwi && g_pKiwi->isVisuallyActive())
            return false;
        if (g_hookCanFastDS && g_hookCanFastDS->m_original)
            return reinterpret_cast<TCanFastDSFn>(g_hookCanFastDS->m_original)(thisptr);
        return false;
    }

    std::string trimLower(std::string s) {
        auto isSpace = [](unsigned char c) { return std::isspace(c) != 0; };
        while (!s.empty() && isSpace(static_cast<unsigned char>(s.front())))
            s.erase(s.begin());
        while (!s.empty() && isSpace(static_cast<unsigned char>(s.back())))
            s.pop_back();
        for (char& c : s)
            c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
        return s;
    }

    bool parseBool(const std::string& v, bool current) {
        const auto s = trimLower(v);
        if (s == "toggle")
            return !current;
        if (s == "1" || s == "true" || s == "on" || s == "yes")
            return true;
        if (s == "0" || s == "false" || s == "off" || s == "no")
            return false;
        return current;
    }

    bool parseRelativeOrAbsoluteFloat(const std::string& raw, float current, float& out) {
        const auto s = trimLower(raw);
        if (s.empty())
            return false;
        try {
            size_t      pos = 0;
            const float v   = std::stof(s, &pos);
            if (pos != s.size() || !std::isfinite(v))
                return false;
            const float res = (s[0] == '+' || s[0] == '-') ? (current + v) : v;
            if (!std::isfinite(res))
                return false;
            out = res;
            return true;
        } catch (...) {
            return false;
        }
    }

    void syncFromConfig(bool initial) {
        if (!g_pKiwi)
            return;

        auto& p = g_pKiwi->params();
        if ((initial || !g_userToggledRuntime) && g_cfgEnabled)
            p.enabled = g_cfgEnabled->value();

        if (initial || !g_userModifiedParams) {
            const std::string presetName = g_cfgPreset ? trimLower(g_cfgPreset->value()) : "balanced";
            if (presetName != "custom" && Kiwi::applyPreset(p, presetName)) {
                // Preset applied; also honor any explicit non-default overrides configured on top
                if (g_cfgCeiling && std::abs(g_cfgCeiling->value() - 0.68f) > 0.0005f)
                    p.ceiling = g_cfgCeiling->value();
                if (g_cfgAggressiveness && std::abs(g_cfgAggressiveness->value() - 0.45f) > 0.0005f)
                    p.aggressiveness = g_cfgAggressiveness->value();
                if (g_cfgAreaSensitivity && std::abs(g_cfgAreaSensitivity->value() - 0.50f) > 0.0005f)
                    p.areaSensitivity = g_cfgAreaSensitivity->value();
                if (g_cfgMicroContrast && std::abs(g_cfgMicroContrast->value() - 0.00f) > 0.0005f)
                    p.microContrast = g_cfgMicroContrast->value();
                if (g_cfgFlashEnabled && !g_cfgFlashEnabled->value())
                    p.flashEnabled = false;
                if (g_cfgFlashStrength && std::abs(g_cfgFlashStrength->value() - 0.75f) > 0.0005f)
                    p.flashStrength = g_cfgFlashStrength->value();
                if (g_cfgFlashAttackMs && std::abs(g_cfgFlashAttackMs->value() - 40.0f) > 0.05f)
                    p.flashAttackMs = g_cfgFlashAttackMs->value();
                if (g_cfgFlashReleaseMs && std::abs(g_cfgFlashReleaseMs->value() - 1200.0f) > 0.5f)
                    p.flashReleaseMs = g_cfgFlashReleaseMs->value();
            } else {
                p.preset = "custom";
                if (g_cfgCeiling)
                    p.ceiling = g_cfgCeiling->value();
                if (g_cfgAggressiveness)
                    p.aggressiveness = g_cfgAggressiveness->value();
                if (g_cfgAreaSensitivity)
                    p.areaSensitivity = g_cfgAreaSensitivity->value();
                if (g_cfgMicroContrast)
                    p.microContrast = g_cfgMicroContrast->value();
                if (g_cfgFlashEnabled)
                    p.flashEnabled = g_cfgFlashEnabled->value();
                if (g_cfgFlashStrength)
                    p.flashStrength = g_cfgFlashStrength->value();
                if (g_cfgFlashAttackMs)
                    p.flashAttackMs = g_cfgFlashAttackMs->value();
                if (g_cfgFlashReleaseMs)
                    p.flashReleaseMs = g_cfgFlashReleaseMs->value();
            }
        }

        if (g_cfgToggleFadeMs)
            p.toggleFadeMs = g_cfgToggleFadeMs->value();

        g_pKiwi->onParamsChanged(false);
    }

    std::string formatStatusJson(bool withTelemetry) {
        if (!g_pKiwi)
            return "{}";
        if (withTelemetry)
            g_pKiwi->requestTelemetry();
        const auto& p = g_pKiwi->params();
        const auto  t = g_pKiwi->telemetry();
        return std::format(
            "{{\n"
            "  \"enabled\": {},\n"
            "  \"preset\": \"{}\",\n"
            "  \"ceiling\": {:.3f},\n"
            "  \"aggressiveness\": {:.3f},\n"
            "  \"areaSensitivity\": {:.3f},\n"
            "  \"microContrast\": {:.3f},\n"
            "  \"flashEnabled\": {},\n"
            "  \"flashStrength\": {:.3f},\n"
            "  \"flashAttackMs\": {:.1f},\n"
            "  \"flashReleaseMs\": {:.1f},\n"
            "  \"toggleFadeMs\": {:.1f},\n"
            "  \"effectiveMix\": {:.3f},\n"
            "  \"globalApl\": {:.3f},\n"
            "  \"peakFlash\": {:.3f},\n"
            "  \"avgReduction\": {:.3f}\n"
            "}}\n",
            p.enabled ? "true" : "false", p.preset, p.ceiling, p.aggressiveness, p.areaSensitivity, p.microContrast, p.flashEnabled ? "true" : "false", p.flashStrength,
            p.flashAttackMs, p.flashReleaseMs, p.toggleFadeMs, t.effectiveMix, t.globalApl, t.peakFlash, t.avgReduction);
    }

    std::string formatStatusText() {
        if (!g_pKiwi)
            return "kiwi: uninitialized\n";
        g_pKiwi->requestTelemetry();
        const auto& p = g_pKiwi->params();
        const auto  t = g_pKiwi->telemetry();
        return std::format(
            "Kiwi Adaptive Highlight Guard\n"
            "  enabled:          {}\n"
            "  preset:           {}\n"
            "  ceiling:          {:.0f}%\n"
            "  aggressiveness:   {:.0f}%\n"
            "  area_sensitivity: {:.0f}%\n"
            "  micro_contrast:   {:.0f}%\n"
            "  flash_enabled:    {}\n"
            "  flash_strength:   {:.0f}%\n"
            "  flash_attack_ms:  {:.0f}ms\n"
            "  flash_release_ms: {:.0f}ms\n"
            "  live_apl:         {:.0f}%\n"
            "  live_flash:       {:.0f}%\n"
            "  live_reduction:   {:.0f}%\n"
            "  diag:             stages={} draws={} exec={} glErr=0x{:x} state={}\n",
            p.enabled ? "on" : "off", p.preset, p.ceiling * 100.0f, p.aggressiveness * 100.0f, p.areaSensitivity * 100.0f, p.microContrast * 100.0f,
            p.flashEnabled ? "on" : "off", p.flashStrength * 100.0f, p.flashAttackMs, p.flashReleaseMs, t.globalApl * 100.0f, t.peakFlash * 100.0f,
            t.avgReduction * 100.0f, t.stageHits, t.passDraws, t.execCompleted, t.lastGlError, t.lastBail);
    }

    SDispatchResult dispatchToggle(std::string arg) {
        if (!g_pKiwi)
            return {.success = false, .error = "kiwi not initialized"};
        auto& p   = g_pKiwi->params();
        const auto s = trimLower(arg);
        if (s.empty() || s == "toggle")
            p.enabled = !p.enabled;
        else
            p.enabled = parseBool(s, p.enabled);
        g_userToggledRuntime = true;
        g_pKiwi->onParamsChanged(p.enabled);
        return {.success = true};
    }

    SDispatchResult dispatchPreset(std::string arg) {
        if (!g_pKiwi)
            return {.success = false, .error = "kiwi not initialized"};
        auto&      p = g_pKiwi->params();
        const auto s = trimLower(arg);

        std::string target = s;
        if (s.empty() || s == "next")
            target = Kiwi::nextPresetName(p.preset, 1);
        else if (s == "prev")
            target = Kiwi::nextPresetName(p.preset, -1);

        if (!Kiwi::applyPreset(p, target))
            return {.success = false, .error = std::format("unknown kiwi preset '{}'", target)};

        g_userModifiedParams = true;
        g_pKiwi->onParamsChanged(false);
        return {.success = true};
    }

    SDispatchResult dispatchCeiling(std::string arg) {
        if (!g_pKiwi)
            return {.success = false, .error = "kiwi not initialized"};
        auto& p   = g_pKiwi->params();
        float val = p.ceiling;
        if (!parseRelativeOrAbsoluteFloat(arg, p.ceiling, val))
            return {.success = false, .error = "expected float or +/-delta"};
        p.ceiling            = val;
        p.preset             = "custom";
        g_userModifiedParams = true;
        g_pKiwi->onParamsChanged(false);
        return {.success = true};
    }

    SDispatchResult dispatchFlash(std::string arg) {
        if (!g_pKiwi)
            return {.success = false, .error = "kiwi not initialized"};
        auto&      p = g_pKiwi->params();
        const auto s = trimLower(arg);
        if (s.empty() || s == "toggle" || s == "on" || s == "off" || s == "true" || s == "false") {
            p.flashEnabled       = parseBool(s.empty() ? "toggle" : s, p.flashEnabled);
            g_userModifiedParams = true;
            g_pKiwi->onParamsChanged(true);
            return {.success = true};
        }
        float val = p.flashStrength;
        if (!parseRelativeOrAbsoluteFloat(s, p.flashStrength, val))
            return {.success = false, .error = "expected toggle/on/off or float"};
        p.flashStrength      = val;
        p.preset             = "custom";
        g_userModifiedParams = true;
        g_pKiwi->onParamsChanged(false);
        return {.success = true};
    }

    SDispatchResult dispatchSet(std::string arg) {
        if (!g_pKiwi)
            return {.success = false, .error = "kiwi not initialized"};

        std::istringstream iss(arg);
        std::string        key, valStr;
        iss >> key >> valStr;
        key = trimLower(key);
        if (key.empty() || valStr.empty())
            return {.success = false, .error = "usage: kiwi:set <param> <value>"};

        auto& p             = g_pKiwi->params();
        bool  resetTemporal = false;

        if (key == "enabled") {
            p.enabled            = parseBool(valStr, p.enabled);
            g_userToggledRuntime = true;
            resetTemporal        = p.enabled;
        } else if (key == "preset") {
            if (!Kiwi::applyPreset(p, trimLower(valStr)))
                return {.success = false, .error = "unknown preset"};
        } else if (key == "flash_enabled" || key == "flashenabled") {
            p.flashEnabled = parseBool(valStr, p.flashEnabled);
            resetTemporal  = true;
        } else {
            float v = 0.0f;
            if (key == "ceiling" && parseRelativeOrAbsoluteFloat(valStr, p.ceiling, v)) {
                p.ceiling = v;
                p.preset  = "custom";
            } else if ((key == "aggressiveness" || key == "aggression") && parseRelativeOrAbsoluteFloat(valStr, p.aggressiveness, v)) {
                p.aggressiveness = v;
                p.preset         = "custom";
            } else if ((key == "area_sensitivity" || key == "areasensitivity" || key == "floater") &&
                       parseRelativeOrAbsoluteFloat(valStr, p.areaSensitivity, v)) {
                p.areaSensitivity = v;
                p.preset          = "custom";
            } else if ((key == "micro_contrast" || key == "microcontrast") && parseRelativeOrAbsoluteFloat(valStr, p.microContrast, v)) {
                p.microContrast = v;
                p.preset        = "custom";
            } else if ((key == "flash_strength" || key == "flashstrength") && parseRelativeOrAbsoluteFloat(valStr, p.flashStrength, v)) {
                p.flashStrength = v;
                p.preset        = "custom";
            } else if ((key == "flash_attack_ms" || key == "flashattackms") && parseRelativeOrAbsoluteFloat(valStr, p.flashAttackMs, v)) {
                p.flashAttackMs = v;
                p.preset        = "custom";
            } else if ((key == "flash_release_ms" || key == "flashreleasems") && parseRelativeOrAbsoluteFloat(valStr, p.flashReleaseMs, v)) {
                p.flashReleaseMs = v;
                p.preset         = "custom";
            } else if ((key == "toggle_fade_ms" || key == "togglefadems") && parseRelativeOrAbsoluteFloat(valStr, p.toggleFadeMs, v)) {
                p.toggleFadeMs = v;
            } else {
                return {.success = false, .error = std::format("unknown or invalid kiwi param '{}'", key)};
            }
        }

        if (key != "enabled")
            g_userModifiedParams = true;
        g_pKiwi->onParamsChanged(resetTemporal);
        return {.success = true};
    }

    SDispatchResult dispatchReset(std::string) {
        if (!g_pKiwi)
            return {.success = false, .error = "kiwi not initialized"};
        auto& p = g_pKiwi->params();
        if (!Kiwi::applyPreset(p, p.preset))
            Kiwi::applyPreset(p, "balanced");
        g_userModifiedParams = true;
        g_pKiwi->onParamsChanged(true);
        return {.success = true};
    }

    void installDirectScanoutHooks() {
        auto dsMatches = HyprlandAPI::findFunctionsByName(g_pHandle, "isDSBlocked");
        for (const auto& m : dsMatches) {
            if (m.demangled.contains("CMonitor::isDSBlocked")) {
                g_hookIsDSBlocked = HyprlandAPI::createFunctionHook(g_pHandle, m.address, reinterpret_cast<void*>(&hkIsDSBlocked));
                if (g_hookIsDSBlocked && !g_hookIsDSBlocked->hook()) {
                    HyprlandAPI::removeFunctionHook(g_pHandle, g_hookIsDSBlocked);
                    g_hookIsDSBlocked = nullptr;
                }
                break;
            }
        }

        auto fastMatches = HyprlandAPI::findFunctionsByName(g_pHandle, "canAttemptDirectScanoutFast");
        for (const auto& m : fastMatches) {
            if (m.demangled.contains("CMonitor::canAttemptDirectScanoutFast")) {
                g_hookCanFastDS = HyprlandAPI::createFunctionHook(g_pHandle, m.address, reinterpret_cast<void*>(&hkCanFastDS));
                if (g_hookCanFastDS && !g_hookCanFastDS->hook()) {
                    HyprlandAPI::removeFunctionHook(g_pHandle, g_hookCanFastDS);
                    g_hookCanFastDS = nullptr;
                }
                break;
            }
        }
    }

} // namespace

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    g_pHandle = handle;

    const std::string clientHash = __hyprland_api_get_client_hash();
    const std::string serverHash = __hyprland_api_get_hash();
    if (clientHash != serverHash) {
        HyprlandAPI::addNotification(handle, "[kiwi] Hyprland ABI mismatch! Rebuild bowerbird-kiwi against your current Hyprland.", CHyprColor{1.0f, 0.35f, 0.45f, 1.0f}, 6000);
        throw std::runtime_error("[kiwi] Version mismatch");
    }

    g_pKiwi = makeUnique<Kiwi::CKiwisRenderer>();

    // Register plugin:kiwi:* config values (Hyprland V2 config API)
    g_cfgEnabled         = makeShared<Config::Values::CBoolValue>("plugin:kiwi:enabled", "Start with Kiwi highlight guard enabled", false);
    g_cfgPreset          = makeShared<Config::Values::CStringValue>("plugin:kiwi:preset", "Preset: gaming, balanced, heavy, or custom", std::string{"balanced"});
    g_cfgCeiling         = makeShared<Config::Values::CFloatValue>("plugin:kiwi:ceiling", "Max highlight brightness ceiling (0.20..1.00)", 0.68f,
                                                            Config::Values::SFloatValueOptions{.min = 0.20f, .max = 1.00f});
    g_cfgAggressiveness  = makeShared<Config::Values::CFloatValue>("plugin:kiwi:aggressiveness", "Total screen light-energy fade-in sensitivity (0.0..1.0)", 0.45f,
                                                                   Config::Values::SFloatValueOptions{.min = 0.0f, .max = 1.0f});
    g_cfgAreaSensitivity = makeShared<Config::Values::CFloatValue>("plugin:kiwi:area_sensitivity", "Shadow protection while taming bright screens (0.0..1.0)", 0.50f,
                                                                   Config::Values::SFloatValueOptions{.min = 0.0f, .max = 1.0f});
    g_cfgMicroContrast   = makeShared<Config::Values::CFloatValue>("plugin:kiwi:micro_contrast", "Local edge and text crispness preservation (0.0..1.0)", 0.00f,
                                                                 Config::Values::SFloatValueOptions{.min = 0.0f, .max = 1.0f});
    g_cfgFlashEnabled    = makeShared<Config::Values::CBoolValue>("plugin:kiwi:flash_enabled", "Enable independent temporal flashbang protection", true);
    g_cfgFlashStrength   = makeShared<Config::Values::CFloatValue>("plugin:kiwi:flash_strength", "Frame-1 bright spike clamp strength (0.0..1.0)", 0.75f,
                                                                 Config::Values::SFloatValueOptions{.min = 0.0f, .max = 1.0f});
    g_cfgFlashAttackMs   = makeShared<Config::Values::CFloatValue>("plugin:kiwi:flash_attack_ms", "Temporal attack time in ms", 40.0f,
                                                                 Config::Values::SFloatValueOptions{.min = 10.0f, .max = 300.0f});
    g_cfgFlashReleaseMs  = makeShared<Config::Values::CFloatValue>("plugin:kiwi:flash_release_ms", "Temporal release time in ms", 1200.0f,
                                                                  Config::Values::SFloatValueOptions{.min = 200.0f, .max = 4000.0f});
    g_cfgToggleFadeMs    = makeShared<Config::Values::CFloatValue>("plugin:kiwi:toggle_fade_ms", "Smooth enable/disable fade duration in ms", 150.0f,
                                                                Config::Values::SFloatValueOptions{.min = 0.0f, .max = 600.0f});

    HyprlandAPI::addConfigValueV2(handle, g_cfgEnabled);
    HyprlandAPI::addConfigValueV2(handle, g_cfgPreset);
    HyprlandAPI::addConfigValueV2(handle, g_cfgCeiling);
    HyprlandAPI::addConfigValueV2(handle, g_cfgAggressiveness);
    HyprlandAPI::addConfigValueV2(handle, g_cfgAreaSensitivity);
    HyprlandAPI::addConfigValueV2(handle, g_cfgMicroContrast);
    HyprlandAPI::addConfigValueV2(handle, g_cfgFlashEnabled);
    HyprlandAPI::addConfigValueV2(handle, g_cfgFlashStrength);
    HyprlandAPI::addConfigValueV2(handle, g_cfgFlashAttackMs);
    HyprlandAPI::addConfigValueV2(handle, g_cfgFlashReleaseMs);
    HyprlandAPI::addConfigValueV2(handle, g_cfgToggleFadeMs);

    // Register dispatchers for Hyprland keybinds & Bowerbird
    HyprlandAPI::addDispatcherV2(handle, "kiwi:toggle", dispatchToggle);
    HyprlandAPI::addDispatcherV2(handle, "kiwi:preset", dispatchPreset);
    HyprlandAPI::addDispatcherV2(handle, "kiwi:ceiling", dispatchCeiling);
    HyprlandAPI::addDispatcherV2(handle, "kiwi:flash", dispatchFlash);
    HyprlandAPI::addDispatcherV2(handle, "kiwi:set", dispatchSet);
    HyprlandAPI::addDispatcherV2(handle, "kiwi:reset", dispatchReset);

    // Register `hyprctl [-j] kiwi [toggle|preset|ceiling|flash|set|reset ...]`
    // Works identically on both Lua and Hyprlang Hyprland configs without Lua dispatch quoting.
    g_hyprctlCmd = HyprlandAPI::registerHyprCtlCommand(handle, IPC::Socket1::SCommand{
        .name    = "kiwi",
        .match   = IPC::Socket1::COMMAND_MATCH_PREFIX,
        .handler = [](const IPC::Socket1::SRequest& req) -> IPC::Socket1::SResponse {
            std::string rest;
            if (req.command.size() > 4) {
                if (!std::isspace(static_cast<unsigned char>(req.command[4])))
                    return IPC::Socket1::SResponse{"unknown command\n"};
                rest = req.command.substr(4);
            }

            std::istringstream iss(rest);
            std::string        subcmd;
            iss >> subcmd;
            subcmd = trimLower(subcmd);

            if (subcmd.empty() || subcmd == "status") {
                if (req.format == IPC::Socket1::FORMAT_JSON)
                    return IPC::Socket1::SResponse{formatStatusJson(false)};
                return IPC::Socket1::SResponse{formatStatusText()};
            }

            if (subcmd == "telemetry") {
                if (req.format == IPC::Socket1::FORMAT_JSON)
                    return IPC::Socket1::SResponse{formatStatusJson(true)};
                return IPC::Socket1::SResponse{formatStatusText()};
            }

            std::string arg;
            std::getline(iss, arg);
            while (!arg.empty() && std::isspace(static_cast<unsigned char>(arg.front())))
                arg.erase(arg.begin());

            SDispatchResult res{.success = false, .error = std::format("unknown kiwi subcommand '{}'", subcmd)};
            if (subcmd == "toggle")
                res = dispatchToggle(arg);
            else if (subcmd == "preset")
                res = dispatchPreset(arg);
            else if (subcmd == "ceiling")
                res = dispatchCeiling(arg);
            else if (subcmd == "flash")
                res = dispatchFlash(arg);
            else if (subcmd == "set")
                res = dispatchSet(arg);
            else if (subcmd == "reset")
                res = dispatchReset(arg);

            if (!res.success)
                return IPC::Socket1::SResponse{std::format("error: {}\n", res.error)};
            if (req.format == IPC::Socket1::FORMAT_JSON)
                return IPC::Socket1::SResponse{formatStatusJson(false)};
            return IPC::Socket1::SResponse{"ok\n"};
        },
    });

    // Subscribe to Hyprland EventBus
    auto& ev               = Event::bus()->m_events;
    g_listenRenderPre      = ev.render.pre.listen([](PHLMONITOR mon) {
        if (g_pKiwi)
            g_pKiwi->onRenderPre(mon);
    });
    g_listenRenderStage    = ev.render.stage.listen([](Event::SRenderStageEvent stageEv) {
        if (g_pKiwi)
            g_pKiwi->onRenderStage(stageEv);
    });
    g_listenMonitorRemoved = ev.monitor.removed.listen([](PHLMONITOR mon) {
        if (g_pKiwi)
            g_pKiwi->onMonitorRemoved(mon);
    });
    g_listenMonitorDestroy = ev.monitor.destroyMon.listen([](PHLMONITOR mon) {
        if (g_pKiwi)
            g_pKiwi->onMonitorRemoved(mon);
    });
    g_listenConfigReloaded = ev.config.reloaded.listen([]() {
        syncFromConfig(false);
    });

    installDirectScanoutHooks();
    syncFromConfig(true);

    LOG(Log::DEBUG, "[kiwi] Bowerbird Kiwi plugin initialized");

    return {
        .name        = "bowerbird-kiwi",
        .description = "Adaptive multi-scale highlight & flashbang guard for light sensitivity and eye floaters",
        .author      = "bowerbird",
        .version     = "0.1.0",
    };
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_listenRenderPre.reset();
    g_listenRenderStage.reset();
    g_listenMonitorRemoved.reset();
    g_listenMonitorDestroy.reset();
    g_listenConfigReloaded.reset();

    if (g_hyprctlCmd) {
        HyprlandAPI::unregisterHyprCtlCommand(g_pHandle, g_hyprctlCmd);
        g_hyprctlCmd.reset();
    }

    HyprlandAPI::removeDispatcher(g_pHandle, "kiwi:toggle");
    HyprlandAPI::removeDispatcher(g_pHandle, "kiwi:preset");
    HyprlandAPI::removeDispatcher(g_pHandle, "kiwi:ceiling");
    HyprlandAPI::removeDispatcher(g_pHandle, "kiwi:flash");
    HyprlandAPI::removeDispatcher(g_pHandle, "kiwi:set");
    HyprlandAPI::removeDispatcher(g_pHandle, "kiwi:reset");

    if (g_hookIsDSBlocked) {
        HyprlandAPI::removeFunctionHook(g_pHandle, g_hookIsDSBlocked);
        g_hookIsDSBlocked = nullptr;
    }
    if (g_hookCanFastDS) {
        HyprlandAPI::removeFunctionHook(g_pHandle, g_hookCanFastDS);
        g_hookCanFastDS = nullptr;
    }

    if (g_pKiwi) {
        g_pKiwi->shutdown();
        g_pKiwi.reset();
    }

    g_cfgEnabled.reset();
    g_cfgPreset.reset();
    g_cfgCeiling.reset();
    g_cfgAggressiveness.reset();
    g_cfgAreaSensitivity.reset();
    g_cfgMicroContrast.reset();
    g_cfgFlashEnabled.reset();
    g_cfgFlashStrength.reset();
    g_cfgFlashAttackMs.reset();
    g_cfgFlashReleaseMs.reset();
    g_cfgToggleFadeMs.reset();
}
