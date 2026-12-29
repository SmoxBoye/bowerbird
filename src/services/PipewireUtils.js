.pragma library

var IGNORED_AUDIO_CONSUMERS = [
    "klang",
    "klangd",
    "klang-gui",
    "dev.klang.klang",
    "pavucontrol",
    "pwvucontrol",
    "qpwgraph",
    "helvum",
    "wireplumber",
    "quickshell",
    "cava",
    "jamesdsp",
    "noisetorch"
];

var KLANG_SINK_FX_PREFIX = "klang.sink.fx.";
var KLANG_SOURCE_FX_PREFIX = "klang.source.fx.";

function cleanBinaryName(raw) {
    if (!raw)
        return "";
    return String(raw)
        .replace(/\s*\(deleted\)$/, "")
        .replace(/^.*\//, "")
        .replace(/^\./, "")
        .replace(/-wrapped$/, "");
}

function isKlangManaged(node) {
    if (!node)
        return false;
    const props = node.properties || {};
    if (String(props["klang.managed"] || "").toLowerCase() === "true")
        return true;
    const name = String(node.name || "").toLowerCase();
    return name.startsWith("klang.");
}

function isKlangDeviceFxInsert(node) {
    if (!node)
        return false;
    const name = String(node.name || "");
    return name.startsWith(KLANG_SINK_FX_PREFIX) || name.startsWith(KLANG_SOURCE_FX_PREFIX);
}

function klangDeviceFxTargetName(node) {
    if (!node)
        return "";
    const name = String(node.name || "");
    if (name.startsWith(KLANG_SINK_FX_PREFIX))
        return name.slice(KLANG_SINK_FX_PREFIX.length);
    if (name.startsWith(KLANG_SOURCE_FX_PREFIX))
        return name.slice(KLANG_SOURCE_FX_PREFIX.length);
    return "";
}

function isKlangInternalFilter(node) {
    if (!node)
        return false;
    const name = String(node.name || "").toLowerCase();
    if (name.startsWith("klang.tap.") || name.startsWith("klang.send.") || name.endsWith(".dsp"))
        return true;
    if (!isKlangManaged(node))
        return false;
    const props = node.properties || {};
    const mc = String(props["media.class"] || "");
    // Klang virtual sinks/sources have Audio/Sink or Audio/Source/Virtual;
    // bare pw_filter DSP inserts and send trims have no media.class.
    if (!mc)
        return true;
    return false;
}

function isKlangVirtualDevice(node) {
    if (!node || isKlangDeviceFxInsert(node) || isKlangInternalFilter(node))
        return false;
    const name = String(node.name || "").toLowerCase();
    return name.startsWith("klang.sink.") || name.startsWith("klang.source.");
}

function isIgnoredAudioNode(node) {
    if (!node)
        return true;

    const props = node.properties || {};
    const role = String(props["media.role"] || "").toLowerCase();
    if (role === "dsp")
        return true;
    if (String(props["stream.monitor"] || "") === "true")
        return true;

    if (isKlangInternalFilter(node) || isKlangDeviceFxInsert(node))
        return true;

    const name = String(node.name || "").toLowerCase();
    if (name === "cava")
        return true;

    const appId = String(props["application.id"] || "").toLowerCase();
    const appName = String(props["application.name"] || "").toLowerCase();
    const bin = cleanBinaryName(props["application.process.binary"] || "").toLowerCase();

    for (let i = 0; i < IGNORED_AUDIO_CONSUMERS.length; i++) {
        const ig = IGNORED_AUDIO_CONSUMERS[i];
        if (appId === ig || appName === ig || bin === ig)
            return true;
    }
    return false;
}
