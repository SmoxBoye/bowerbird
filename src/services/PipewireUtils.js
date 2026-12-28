.pragma library

var IGNORED_AUDIO_CONSUMERS = [
    "com.github.wwmm.easyeffects",
    "easyeffects",
    "easy effects",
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

function cleanBinaryName(raw) {
    if (!raw)
        return "";
    return String(raw)
        .replace(/\s*\(deleted\)$/, "")
        .replace(/^.*\//, "")
        .replace(/^\./, "")
        .replace(/-wrapped$/, "");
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

    const name = String(node.name || "").toLowerCase();
    if (name.startsWith("ee_") || name.startsWith("easyeffects") || name === "cava")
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
