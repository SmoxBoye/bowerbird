.pragma library

// Curated catalog of everyday Emojis + Nerd Font (Material Design / Dev / UI) glyphs.
// Pure JS, zero external dependencies.

const ENTRIES = [
    // --- Smileys & Reactions ---
    { ch: "😀", name: "Grinning Face", aliases: "smile happy grin joy", cat: "Emoji" },
    { ch: "😁", name: "Beaming Face", aliases: "smile grin teeth happy", cat: "Emoji" },
    { ch: "😂", name: "Face with Tears of Joy", aliases: "laugh lol lmao cry funny", cat: "Emoji" },
    { ch: "🤣", name: "Rolling on the Floor Laughing", aliases: "rofl lmao laugh funny", cat: "Emoji" },
    { ch: "😊", name: "Smiling Face with Smiling Eyes", aliases: "blush happy warm cute", cat: "Emoji" },
    { ch: "😉", name: "Winking Face", aliases: "wink flirt", cat: "Emoji" },
    { ch: "😎", name: "Smiling Face with Sunglasses", aliases: "cool shades chill", cat: "Emoji" },
    { ch: "🥰", name: "Smiling Face with Hearts", aliases: "love adore crush", cat: "Emoji" },
    { ch: "😍", name: "Heart Eyes", aliases: "love crush heart", cat: "Emoji" },
    { ch: "🤩", name: "Star-Struck", aliases: "excited wow star amazed", cat: "Emoji" },
    { ch: "🤔", name: "Thinking Face", aliases: "think hmm wonder ponder", cat: "Emoji" },
    { ch: "🤨", name: "Face with Raised Eyebrow", aliases: "sus skeptical doubt", cat: "Emoji" },
    { ch: "😐", name: "Neutral Face", aliases: "meh pokerface blank", cat: "Emoji" },
    { ch: "🙄", name: "Face with Rolling Eyes", aliases: "eyeroll annoyed bruh", cat: "Emoji" },
    { ch: "😏", name: "Smirking Face", aliases: "smirk smug", cat: "Emoji" },
    { ch: "😌", name: "Relieved Face", aliases: "relief calm peace", cat: "Emoji" },
    { ch: "😴", name: "Sleeping Face", aliases: "sleep zzz tired bedtime", cat: "Emoji" },
    { ch: "😅", name: "Grinning Face with Sweat", aliases: "sweat awkward nervous phew", cat: "Emoji" },
    { ch: "😬", name: "Grimacing Face", aliases: "awkward yikes cringe eek", cat: "Emoji" },
    { ch: "🤯", name: "Exploding Head", aliases: "mindblown shocked boom wow", cat: "Emoji" },
    { ch: "😳", name: "Flushed Face", aliases: "blush shocked embarrassed", cat: "Emoji" },
    { ch: "🥺", name: "Pleading Face", aliases: "puppy please cute uwu", cat: "Emoji" },
    { ch: "😢", name: "Crying Face", aliases: "sad tear cry", cat: "Emoji" },
    { ch: "😭", name: "Loudly Crying Face", aliases: "sob cry sad laugh", cat: "Emoji" },
    { ch: "😤", name: "Face with Steam from Nose", aliases: "huff annoyed triumph mad", cat: "Emoji" },
    { ch: "😠", name: "Angry Face", aliases: "mad angry rage", cat: "Emoji" },
    { ch: "🤬", name: "Face with Symbols on Mouth", aliases: "swear curse mad rage", cat: "Emoji" },
    { ch: "😈", name: "Smiling Face with Horns", aliases: "devil evil mischievous", cat: "Emoji" },
    { ch: "💀", name: "Skull", aliases: "dead rip ded bruh skeleton", cat: "Emoji" },
    { ch: "🤡", name: "Clown Face", aliases: "clown fool", cat: "Emoji" },
    { ch: "👻", name: "Ghost", aliases: "spooky boo ghost", cat: "Emoji" },
    { ch: "🤖", name: "Robot", aliases: "bot ai robot tech", cat: "Emoji" },
    { ch: "🫡", name: "Saluting Face", aliases: "salute respect o7", cat: "Emoji" },
    { ch: "🫠", name: "Melting Face", aliases: "melt hot awkward", cat: "Emoji" },
    { ch: "🫣", name: "Face with Peeking Eye", aliases: "peek shy nervous", cat: "Emoji" },
    { ch: "🫂", name: "People Hugging", aliases: "hug comfort", cat: "Emoji" },

    // --- Hands & Gestures ---
    { ch: "👍", name: "Thumbs Up", aliases: "ok yes good lgtm +1 approve", cat: "Emoji" },
    { ch: "👎", name: "Thumbs Down", aliases: "no bad -1 reject", cat: "Emoji" },
    { ch: "👏", name: "Clapping Hands", aliases: "clap bravo applause", cat: "Emoji" },
    { ch: "🙌", name: "Raising Hands", aliases: "hooray celebrate yay", cat: "Emoji" },
    { ch: "🙏", name: "Folded Hands", aliases: "please thanks pray namaste", cat: "Emoji" },
    { ch: "🤝", name: "Handshake", aliases: "deal agree partner", cat: "Emoji" },
    { ch: "👋", name: "Waving Hand", aliases: "hi hello bye wave", cat: "Emoji" },
    { ch: "✌️", name: "Victory Hand", aliases: "peace v", cat: "Emoji" },
    { ch: "🤞", name: "Crossed Fingers", aliases: "luck hope fingers", cat: "Emoji" },
    { ch: "👌", name: "OK Hand", aliases: "ok perfect nice", cat: "Emoji" },
    { ch: "💪", name: "Flexed Biceps", aliases: "strong muscle gym power", cat: "Emoji" },
    { ch: "👀", name: "Eyes", aliases: "look see watch sus", cat: "Emoji" },
    { ch: "🧠", name: "Brain", aliases: "smart think iq bigbrain", cat: "Emoji" },
    { ch: "🫶", name: "Heart Hands", aliases: "love heart thanks", cat: "Emoji" },
    { ch: "🤷", name: "Person Shrugging", aliases: "shrug idk dunno", cat: "Emoji" },
    { ch: "🤦", name: "Person Facepalming", aliases: "facepalm doh", cat: "Emoji" },

    // --- Hearts, Symbols & Status ---
    { ch: "❤️", name: "Red Heart", aliases: "love heart", cat: "Emoji" },
    { ch: "💙", name: "Blue Heart", aliases: "love blue heart", cat: "Emoji" },
    { ch: "💚", name: "Green Heart", aliases: "love green heart", cat: "Emoji" },
    { ch: "💛", name: "Yellow Heart", aliases: "love yellow heart", cat: "Emoji" },
    { ch: "💜", name: "Purple Heart", aliases: "love purple heart", cat: "Emoji" },
    { ch: "🖤", name: "Black Heart", aliases: "love dark heart", cat: "Emoji" },
    { ch: "🔥", name: "Fire", aliases: "lit hot flame burn", cat: "Emoji" },
    { ch: "✨", name: "Sparkles", aliases: "magic shiny stars clean", cat: "Emoji" },
    { ch: "⭐", name: "Star", aliases: "star favorite", cat: "Emoji" },
    { ch: "🌟", name: "Glowing Star", aliases: "star shine", cat: "Emoji" },
    { ch: "⚡", name: "High Voltage", aliases: "zap lightning fast power", cat: "Emoji" },
    { ch: "💥", name: "Collision", aliases: "boom crash bang", cat: "Emoji" },
    { ch: "💯", name: "Hundred Points", aliases: "100 perfect agree", cat: "Emoji" },
    { ch: "🎉", name: "Party Popper", aliases: "tada celebrate congrats party", cat: "Emoji" },
    { ch: "🚀", name: "Rocket", aliases: "launch ship deploy fast", cat: "Emoji" },
    { ch: "✅", name: "Check Mark Button", aliases: "check done yes ok pass green", cat: "Emoji" },
    { ch: "❌", name: "Cross Mark", aliases: "x no fail wrong error red", cat: "Emoji" },
    { ch: "⚠️", name: "Warning", aliases: "warn alert caution", cat: "Emoji" },
    { ch: "❗", name: "Exclamation Mark", aliases: "important alert bang", cat: "Emoji" },
    { ch: "❓", name: "Question Mark", aliases: "question what help", cat: "Emoji" },
    { ch: "💡", name: "Light Bulb", aliases: "idea tip smart", cat: "Emoji" },
    { ch: "📌", name: "Pushpin", aliases: "pin note bookmark", cat: "Emoji" },
    { ch: "🔒", name: "Locked", aliases: "lock secure private password", cat: "Emoji" },
    { ch: "🔓", name: "Unlocked", aliases: "unlock open", cat: "Emoji" },
    { ch: "🔑", name: "Key", aliases: "key ssh auth password", cat: "Emoji" },
    { ch: "🛠️", name: "Hammer and Wrench", aliases: "tools fix build dev", cat: "Emoji" },
    { ch: "⚙️", name: "Gear", aliases: "settings config gear", cat: "Emoji" },
    { ch: "🐛", name: "Bug", aliases: "bug issue debug", cat: "Emoji" },
    { ch: "🧪", name: "Test Tube", aliases: "test lab experiment", cat: "Emoji" },
    { ch: "📦", name: "Package", aliases: "box pkg nix release", cat: "Emoji" },
    { ch: "📝", name: "Memo", aliases: "note write docs edit", cat: "Emoji" },
    { ch: "💻", name: "Laptop", aliases: "computer pc code dev", cat: "Emoji" },
    { ch: "🖥️", name: "Desktop Computer", aliases: "monitor screen pc", cat: "Emoji" },
    { ch: "🎧", name: "Headphone", aliases: "audio music headset", cat: "Emoji" },
    { ch: "🎵", name: "Musical Note", aliases: "music song audio", cat: "Emoji" },
    { ch: "🎮", name: "Video Game", aliases: "game gaming controller", cat: "Emoji" },
    { ch: "🀄", name: "Mahjong Red Dragon", aliases: "mahjong riichi chun tile", cat: "Emoji" },
    { ch: "🎲", name: "Game Die", aliases: "dice rng random", cat: "Emoji" },
    { ch: "🏆", name: "Trophy", aliases: "win cup champion", cat: "Emoji" },
    { ch: "⏱️", name: "Stopwatch", aliases: "timer clock time", cat: "Emoji" },
    { ch: "📅", name: "Calendar", aliases: "date schedule", cat: "Emoji" },
    { ch: "🔔", name: "Bell", aliases: "notification alert ping", cat: "Emoji" },
    { ch: "🔕", name: "Bell with Slash", aliases: "mute dnd silent", cat: "Emoji" },
    { ch: "🔋", name: "Battery", aliases: "power charge", cat: "Emoji" },
    { ch: "🔌", name: "Electric Plug", aliases: "plug charger power", cat: "Emoji" },
    { ch: "🗑️", name: "Wastebasket", aliases: "trash delete remove", cat: "Emoji" },
    { ch: "🔍", name: "Magnifying Glass", aliases: "search find grep", cat: "Emoji" },
    { ch: "🔗", name: "Link", aliases: "url chain link", cat: "Emoji" },
    { ch: "➡️", name: "Right Arrow", aliases: "arrow right next", cat: "Emoji" },
    { ch: "⬅️", name: "Left Arrow", aliases: "arrow left back", cat: "Emoji" },
    { ch: "⬆️", name: "Up Arrow", aliases: "arrow up", cat: "Emoji" },
    { ch: "⬇️", name: "Down Arrow", aliases: "arrow down", cat: "Emoji" },

    // --- Food, Drink, Nature, Animals, Flags ---
    { ch: "☕", name: "Hot Beverage", aliases: "coffee tea caffeine morning", cat: "Emoji" },
    { ch: "🍵", name: "Teacup Without Handle", aliases: "tea matcha green japanese", cat: "Emoji" },
    { ch: "🍺", name: "Beer Mug", aliases: "beer drink cheers", cat: "Emoji" },
    { ch: "🍕", name: "Pizza", aliases: "food pizza", cat: "Emoji" },
    { ch: "🍜", name: "Steaming Bowl", aliases: "ramen noodles food", cat: "Emoji" },
    { ch: "🍣", name: "Sushi", aliases: "sushi food japanese", cat: "Emoji" },
    { ch: "🍔", name: "Hamburger", aliases: "burger food", cat: "Emoji" },
    { ch: "🍰", name: "Shortcake", aliases: "cake dessert birthday", cat: "Emoji" },
    { ch: "🥝", name: "Kiwi Fruit", aliases: "kiwi fruit", cat: "Emoji" },
    { ch: "🐦", name: "Bird", aliases: "bird bowerbird", cat: "Emoji" },
    { ch: "🐱", name: "Cat Face", aliases: "cat kitty meow", cat: "Emoji" },
    { ch: "🐶", name: "Dog Face", aliases: "dog puppy woof", cat: "Emoji" },
    { ch: "🐧", name: "Penguin", aliases: "linux tux penguin", cat: "Emoji" },
    { ch: "🦊", name: "Fox", aliases: "fox firefox", cat: "Emoji" },
    { ch: "❄️", name: "Snowflake", aliases: "nix snow cold winter", cat: "Emoji" },
    { ch: "☀️", name: "Sun", aliases: "sun bright day weather", cat: "Emoji" },
    { ch: "🌙", name: "Crescent Moon", aliases: "moon night sleep dark", cat: "Emoji" },
    { ch: "🌧️", name: "Cloud with Rain", aliases: "rain weather", cat: "Emoji" },
    { ch: "🌈", name: "Rainbow", aliases: "rainbow colors", cat: "Emoji" },
    { ch: "🌸", name: "Cherry Blossom", aliases: "sakura flower japan spring", cat: "Emoji" },
    { ch: "🇸🇪", name: "Flag: Sweden", aliases: "se sweden sverige flag", cat: "Emoji" },
    { ch: "🇯🇵", name: "Flag: Japan", aliases: "jp japan nihon flag", cat: "Emoji" },
    { ch: "🇺🇸", name: "Flag: United States", aliases: "us usa flag", cat: "Emoji" },
    { ch: "🇬🇧", name: "Flag: United Kingdom", aliases: "uk gb english flag", cat: "Emoji" },
    { ch: "🇪🇺", name: "Flag: European Union", aliases: "eu europe flag", cat: "Emoji" },

    // --- Nerd Font Glyphs (JetBrainsMono Nerd Font / MDI / Dev) ---
    { ch: "󱄅", name: "NixOS Logo", aliases: "nix nixos snowflake linux", cat: "Nerd Font" },
    { ch: "", name: "NixOS (FA)", aliases: "nix nixos snowflake", cat: "Nerd Font" },
    { ch: "", name: "Linux Tux", aliases: "linux penguin os", cat: "Nerd Font" },
    { ch: "", name: "Git", aliases: "git vcs repo", cat: "Nerd Font" },
    { ch: "", name: "Git Branch", aliases: "git branch merge", cat: "Nerd Font" },
    { ch: "", name: "GitHub", aliases: "github octocat git", cat: "Nerd Font" },
    { ch: "󰆍", name: "Terminal Console", aliases: "terminal shell cli bash kitty", cat: "Nerd Font" },
    { ch: "", name: "Terminal Prompt", aliases: "terminal shell prompt", cat: "Nerd Font" },
    { ch: "", name: "CPU Chip", aliases: "cpu processor chip hardware", cat: "Nerd Font" },
    { ch: "", name: "Memory RAM", aliases: "ram memory hardware", cat: "Nerd Font" },
    { ch: "", name: "Temperature Thermometer", aliases: "temp thermal cpu heat", cat: "Nerd Font" },
    { ch: "󰋊", name: "Hard Disk Drive", aliases: "disk drive storage hdd ssd", cat: "Nerd Font" },
    { ch: "󰤨", name: "Wi-Fi Full", aliases: "wifi wireless signal network", cat: "Nerd Font" },
    { ch: "󰤥", name: "Wi-Fi Good", aliases: "wifi wireless signal", cat: "Nerd Font" },
    { ch: "󰤢", name: "Wi-Fi Fair", aliases: "wifi wireless signal", cat: "Nerd Font" },
    { ch: "󰤮", name: "Wi-Fi Off", aliases: "wifi off disconnected", cat: "Nerd Font" },
    { ch: "󰈀", name: "Ethernet", aliases: "wired lan ethernet network", cat: "Nerd Font" },
    { ch: "󰖂", name: "VPN Shield", aliases: "vpn wireguard shield tunnel", cat: "Nerd Font" },
    { ch: "󰂯", name: "Bluetooth", aliases: "bluetooth bt wireless", cat: "Nerd Font" },
    { ch: "󰂱", name: "Bluetooth Connected", aliases: "bluetooth bt connected", cat: "Nerd Font" },
    { ch: "󰂲", name: "Bluetooth Off", aliases: "bluetooth bt off disabled", cat: "Nerd Font" },
    { ch: "󰕾", name: "Volume High", aliases: "audio sound speaker volume", cat: "Nerd Font" },
    { ch: "󰖀", name: "Volume Medium", aliases: "audio sound volume", cat: "Nerd Font" },
    { ch: "󰖁", name: "Volume Muted", aliases: "audio mute silent", cat: "Nerd Font" },
    { ch: "󰍬", name: "Microphone", aliases: "mic audio voice input", cat: "Nerd Font" },
    { ch: "󰍭", name: "Microphone Muted", aliases: "mic mute silent", cat: "Nerd Font" },
    { ch: "󰋋", name: "Headphones", aliases: "headset audio music", cat: "Nerd Font" },
    { ch: "󰍽", name: "Mouse", aliases: "mouse pointer wireless", cat: "Nerd Font" },
    { ch: "󰌌", name: "Keyboard", aliases: "keyboard input layout", cat: "Nerd Font" },
    { ch: "󰁹", name: "Battery Full", aliases: "battery power 100", cat: "Nerd Font" },
    { ch: "󰂄", name: "Battery Charging", aliases: "battery charge power bolt", cat: "Nerd Font" },
    { ch: "󰂃", name: "Battery Alert", aliases: "battery low critical warn", cat: "Nerd Font" },
    { ch: "󰌪", name: "Power Saver Leaf", aliases: "leaf eco power saver battery", cat: "Nerd Font" },
    { ch: "󰾅", name: "Power Balanced", aliases: "speedometer normal balanced", cat: "Nerd Font" },
    { ch: "󰓅", name: "Power Performance", aliases: "speedometer fast performance", cat: "Nerd Font" },
    { ch: "󰃠", name: "Brightness High", aliases: "sun brightness light display", cat: "Nerd Font" },
    { ch: "󰃟", name: "Brightness Medium", aliases: "sun brightness kiwi light", cat: "Nerd Font" },
    { ch: "󰃞", name: "Brightness Low", aliases: "sun brightness dim", cat: "Nerd Font" },
    { ch: "󰅶", name: "Caffeine / Coffee", aliases: "coffee caffeine awake cup", cat: "Nerd Font" },
    { ch: "󱎫", name: "Timer / Stopwatch", aliases: "timer countdown clock stopwatch", cat: "Nerd Font" },
    { ch: "󰂚", name: "Notification Bell", aliases: "bell notify alert", cat: "Nerd Font" },
    { ch: "󰂛", name: "Notification DND", aliases: "bell off dnd mute", cat: "Nerd Font" },
    { ch: "󰌾", name: "Lock", aliases: "lock security password", cat: "Nerd Font" },
    { ch: "󰌿", name: "Unlock", aliases: "unlock open security", cat: "Nerd Font" },
    { ch: "󰒃", name: "Shield", aliases: "shield stream protect security", cat: "Nerd Font" },
    { ch: "󰗹", name: "Eye Off / Privacy Blur", aliases: "privacy blur hide eye", cat: "Nerd Font" },
    { ch: "󰈈", name: "Eye / Visible", aliases: "eye view show visible", cat: "Nerd Font" },
    { ch: "󰤄", name: "Suspend / Moon", aliases: "sleep suspend moon night", cat: "Nerd Font" },
    { ch: "󰜉", name: "Reboot / Restart", aliases: "reboot restart refresh", cat: "Nerd Font" },
    { ch: "󰐥", name: "Power / Shutdown", aliases: "power shutdown off", cat: "Nerd Font" },
    { ch: "󰐊", name: "Play", aliases: "media play start", cat: "Nerd Font" },
    { ch: "󰏤", name: "Pause", aliases: "media pause stop", cat: "Nerd Font" },
    { ch: "󰒮", name: "Previous Track", aliases: "media prev back skip", cat: "Nerd Font" },
    { ch: "󰒭", name: "Next Track", aliases: "media next forward skip", cat: "Nerd Font" },
    { ch: "󰎆", name: "Music Note", aliases: "music audio song track", cat: "Nerd Font" },
    { ch: "󰅌", name: "Clipboard", aliases: "clipboard copy paste history", cat: "Nerd Font" },
    { ch: "󰆴", name: "Trash / Delete", aliases: "trash delete remove bin", cat: "Nerd Font" },
    { ch: "󰍉", name: "Search", aliases: "search find magnifier", cat: "Nerd Font" },
    { ch: "󰃬", name: "Calculator", aliases: "calc math numbers", cat: "Nerd Font" },
    { ch: "󰑐", name: "Refresh / Reload", aliases: "refresh reload sync scan", cat: "Nerd Font" },
    { ch: "󰅖", name: "Close / X", aliases: "close cancel dismiss x", cat: "Nerd Font" },
    { ch: "󰄬", name: "Checkmark", aliases: "check ok done yes", cat: "Nerd Font" },
    { ch: "󰀨", name: "Alert Circle", aliases: "error warning info alert", cat: "Nerd Font" },
    { ch: "󰁍", name: "Arrow Left", aliases: "arrow left back", cat: "Nerd Font" },
    { ch: "󰁔", name: "Arrow Right", aliases: "arrow right forward next", cat: "Nerd Font" },
    { ch: "󰅂", name: "Chevron Right", aliases: "chevron right arrow", cat: "Nerd Font" },
    { ch: "󰅀", name: "Chevron Down", aliases: "chevron down arrow", cat: "Nerd Font" },
    { ch: "󰍹", name: "Monitor / Display", aliases: "monitor screen display", cat: "Nerd Font" },
    { ch: "󰄀", name: "Camera / Webcam", aliases: "camera webcam photo video", cat: "Nerd Font" },
    { ch: "󰖯", name: "Window", aliases: "window app workspace hyprland", cat: "Nerd Font" },
    { ch: "󰒲", name: "Bedtime Zzz", aliases: "sleep bedtime zzz night", cat: "Nerd Font" },
    { ch: "󱐋", name: "Lightning Bolt", aliases: "flash bolt fast zap power", cat: "Nerd Font" }
];

function search(query, maxCount) {
    const cap = maxCount || 24;
    const q = String(query || "").trim().toLowerCase();
    if (!q)
        return ENTRIES.slice(0, cap);

    const terms = q.split(/\s+/).filter(Boolean);
    const hits = [];

    for (let i = 0; i < ENTRIES.length; i++) {
        const e = ENTRIES[i];
        const nameLow = e.name.toLowerCase();
        const aliasLow = e.aliases.toLowerCase();
        const catLow = e.cat.toLowerCase();
        const hay = nameLow + " " + aliasLow + " " + catLow;

        let allMatch = true;
        let score = 0;
        for (let t = 0; t < terms.length; t++) {
            const term = terms[t];
            if (nameLow === term) {
                score += 1000;
            } else if (nameLow.startsWith(term)) {
                score += 750;
            } else if (aliasLow.split(" ").indexOf(term) >= 0) {
                score += 650;
            } else if (nameLow.includes(term)) {
                score += 500;
            } else if (hay.includes(term)) {
                score += 350;
            } else {
                allMatch = false;
                break;
            }
        }
        if (allMatch)
            hits.push({ entry: e, score: score });
    }

    hits.sort((a, b) => b.score - a.score);
    const out = [];
    for (let j = 0; j < hits.length && j < cap; j++)
        out.push(hits[j].entry);
    return out;
}
