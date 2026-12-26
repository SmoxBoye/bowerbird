.pragma library

// Complete Riichi Mahjong quick-reference for Bowerbird Launcher:
//  - All standard WRC / Tenhou / Mahjong Soul / Riichi City yaku
//  - Instant Han + Fu score chart lookup (e.g. "3 han 40 fu", "4h 30f", "2 50")
//  - Common Riichi rules, wait shapes, and terminology glossary
//
// Tile notation in `example`: groups separated by spaces, e.g. "234m 567p 234s 888s 55p"
// Suits: m = manzu (characters), p = pinzu (dots), s = souzu (bamboo),
//        z = honors (1=East 東, 2=South 南, 3=West 西, 4=North 北, 5=White 白, 6=Green 發, 7=Red 中).

var HONOR_LABELS = {
    "1": { label: "東", suit: "wind" },
    "2": { label: "南", suit: "wind" },
    "3": { label: "西", suit: "wind" },
    "4": { label: "北", suit: "wind" },
    "5": { label: "白", suit: "dragon-white" },
    "6": { label: "發", suit: "dragon-green" },
    "7": { label: "中", suit: "dragon-red" }
};

var YAKU = [
    // ===================== 1 HAN =====================
    {
        id: "yaku-riichi",
        category: "yaku",
        romaji: "Riichi",
        english: "Ready Hand",
        jp: "立直",
        kana: "リーチ",
        glyph: "立",
        hanClosed: 1,
        hanOpen: 0,
        tier: "1",
        summary: "Declare tenpai on a closed hand with a 1,000-point bet.",
        details: "Requires a fully closed (menzen) tenpai hand and at least 1,000 points. Locks your hand (only tsumogiri or safe closed kans allowed), enables Ippatsu and Ura Dora.",
        example: "234m 456p 678s 78s 55p",
        keywords: "1 han closed ready bet ura dora menzen tenpai",
        unifiedAliases: ["riichi", "立直", "リーチ"]
    },
    {
        id: "yaku-ippatsu",
        category: "yaku",
        romaji: "Ippatsu",
        english: "One-Shot",
        jp: "一発",
        kana: "イッパツ",
        glyph: "発",
        hanClosed: 1,
        hanOpen: 0,
        tier: "1",
        summary: "Win within one uninterrupted go-around after declaring Riichi.",
        details: "Win by Ron or Tsumo before your next discard after declaring Riichi. Any call (Chi, Pon, or Kan) by any player cancels Ippatsu.",
        example: "",
        keywords: "1 han closed riichi one shot turn",
        unifiedAliases: ["ippatsu", "一発", "イッパツ"]
    },
    {
        id: "yaku-tsumo",
        category: "yaku",
        romaji: "Menzen Tsumo",
        english: "Fully Concealed Hand",
        jp: "門前清自摸和",
        kana: "ツモ",
        glyph: "摸",
        hanClosed: 1,
        hanOpen: 0,
        tier: "1",
        summary: "Self-draw the winning tile with a completely closed hand.",
        details: "Must not have made any open calls (Chi, Pon, or open Kan). Closed Kans are still allowed.",
        example: "123m 456p 789s 345p 99m",
        keywords: "1 han closed menzenchin tsumohou self draw concealed",
        unifiedAliases: ["menzen tsumo", "menzenchin", "tsumohou", "門前清自摸和"]
    },
    {
        id: "yaku-pinfu",
        category: "yaku",
        romaji: "Pinfu",
        english: "No-Points Hand",
        jp: "平和",
        kana: "ピンフ",
        glyph: "平",
        hanClosed: 1,
        hanOpen: 0,
        tier: "1",
        summary: "Closed hand with 4 sequences, non-value pair, and a two-sided wait.",
        details: "All 4 melds must be sequences (no triplets), the pair cannot be dragons/seat wind/round wind, and the final wait must be ryanmen (two-sided, e.g. 45 waiting on 3 or 6).",
        example: "234m 567m 345p 67s 88p",
        keywords: "1 han closed sequence ryanmen two sided wait no fu",
        unifiedAliases: ["pinfu", "平和", "ピンフ"]
    },
    {
        id: "yaku-tanyao",
        category: "yaku",
        romaji: "Tanyao",
        english: "All Simples",
        jp: "断幺九",
        kana: "タンヤオ",
        glyph: "断",
        hanClosed: 1,
        hanOpen: 1,
        tier: "1",
        summary: "Hand made exclusively of simple tiles (2 through 8).",
        details: "Zero terminals (1s, 9s) and zero honors (winds, dragons). Open Tanyao (Kuitan) is valid in standard modern Riichi rules.",
        example: "234m 456p 678s 333p 55m",
        keywords: "1 han open closed kuitan all simples 2-8 no terminals honors",
        unifiedAliases: ["tanyao", "all simples", "kuitan", "断幺九", "タンヤオ"]
    },
    {
        id: "yaku-iipeikou",
        category: "yaku",
        romaji: "Iipeikou",
        english: "Pure Double Sequence",
        jp: "一盃口",
        kana: "イーペーコー",
        glyph: "盃",
        hanClosed: 1,
        hanOpen: 0,
        tier: "1",
        summary: "Two identical sequences in the same suit (closed only).",
        details: "Contains two exact copies of the same sequence, such as 234m 234m. Cannot be combined with Chiitoitsu; upgrades to Ryanpeikou (3 han) if you have two pairs of identical sequences.",
        example: "234m 234m 567p 789s 11z",
        keywords: "1 han closed double sequence identical twin",
        unifiedAliases: ["iipeikou", "pure double sequence", "一盃口", "イーペーコー"]
    },
    {
        id: "yaku-yakuhai",
        category: "yaku",
        romaji: "Yakuhai",
        english: "Value Honor Triplet",
        jp: "役牌",
        kana: "ヤクハイ",
        glyph: "中",
        hanClosed: 1,
        hanOpen: 1,
        tier: "1",
        summary: "Triplet or quad of any dragon, your seat wind, or the round wind.",
        details: "Each qualifying triplet/quad awards 1 han (stacks!). Double wind (e.g. East in East round as East seat) awards 2 han for a single triplet.",
        example: "777z 234m 567p 678s 22m",
        keywords: "1 han open closed dragon wind fanpai sangenpai haku hatsu chun east south west north",
        unifiedAliases: ["yakuhai", "fanpai", "役牌", "ヤクハイ"]
    },
    {
        id: "yaku-rinshan",
        category: "yaku",
        romaji: "Rinshan Kaihou",
        english: "After a Kan",
        jp: "嶺上開花",
        kana: "リンシャンカイホウ",
        glyph: "嶺",
        hanClosed: 1,
        hanOpen: 1,
        tier: "1",
        summary: "Win on the dead-wall replacement tile drawn after calling Kan.",
        details: "Counts as Tsumo. Works on closed, open, or added Kans. Cannot combine with Pinfu.",
        example: "",
        keywords: "1 han open closed kan dead wall replacement after a kan",
        unifiedAliases: ["rinshan", "rinshan kaihou", "after a kan", "嶺上開花"]
    },
    {
        id: "yaku-chankan",
        category: "yaku",
        romaji: "Chankan",
        english: "Robbing a Kan",
        jp: "槍槓",
        kana: "チャンカン",
        glyph: "槍",
        hanClosed: 1,
        hanOpen: 1,
        tier: "1",
        summary: "Call Ron on a tile another player adds to an open Pon to make a Kan.",
        details: "Normally only works against added Kans (shouminkan). Kokushi Musou is the sole exception that can rob a closed Kan.",
        example: "",
        keywords: "1 han open closed robbing a kan ron",
        unifiedAliases: ["chankan", "robbing a kan", "槍槓", "チャンカン"]
    },
    {
        id: "yaku-haitei",
        category: "yaku",
        romaji: "Haitei Raoyue",
        english: "Under the Sea",
        jp: "海底撈月",
        kana: "ハイテイ",
        glyph: "海",
        hanClosed: 1,
        hanOpen: 1,
        tier: "1",
        summary: "Win by Tsumo on the very last drawable tile of the live wall.",
        details: "Applies to the final draw before exhaustive draw (ryuukyoku). Cannot combine with Rinshan Kaihou.",
        example: "",
        keywords: "1 han open closed last tile draw tsumo under the sea",
        unifiedAliases: ["haitei", "haitei raoyue", "under the sea", "海底撈月"]
    },
    {
        id: "yaku-houtei",
        category: "yaku",
        romaji: "Houtei Raoyui",
        english: "Under the River",
        jp: "河底撈魚",
        kana: "ホウテイ",
        glyph: "河",
        hanClosed: 1,
        hanOpen: 1,
        tier: "1",
        summary: "Win by Ron on the very last discard of the hand.",
        details: "Applies when winning off the discard following the final live-wall draw.",
        example: "",
        keywords: "1 han open closed last discard ron under the river",
        unifiedAliases: ["houtei", "houtei raoyui", "under the river", "河底撈魚"]
    },

    // ===================== 2 HAN =====================
    {
        id: "yaku-double-riichi",
        category: "yaku",
        romaji: "Double Riichi",
        english: "First-Turn Riichi",
        jp: "両立直",
        kana: "ダブルリーチ",
        glyph: "両",
        hanClosed: 2,
        hanOpen: 0,
        tier: "2",
        summary: "Declare Riichi on your very first uninterrupted turn.",
        details: "Replaces normal Riichi (2 han total, not 3). Cancelled if any player makes a Chi, Pon, or Kan before your first draw.",
        example: "",
        keywords: "2 han closed daburii double riichi first turn",
        unifiedAliases: ["double riichi", "daburii", "両立直", "ダブルリーチ"]
    },
    {
        id: "yaku-chiitoitsu",
        category: "yaku",
        romaji: "Chiitoitsu",
        english: "Seven Pairs",
        jp: "七対子",
        kana: "チートイツ",
        glyph: "七",
        hanClosed: 2,
        hanOpen: 0,
        tier: "2",
        summary: "Seven distinct pairs (closed only, always 25 fu).",
        details: "All 7 pairs must be different tiles (four of the same tile does NOT count as two pairs). Always scored at a fixed 25 fu.",
        example: "11m 44m 22p 88p 33s 99s 66z",
        keywords: "2 han closed seven pairs 7 pairs 25 fu chiitoi",
        unifiedAliases: ["chiitoitsu", "chiitoi", "seven pairs", "七対子", "チートイツ"]
    },
    {
        id: "yaku-sanshoku-doujun",
        category: "yaku",
        romaji: "Sanshoku Doujun",
        english: "Mixed Triple Sequence",
        jp: "三色同順",
        kana: "サンショク",
        glyph: "三",
        hanClosed: 2,
        hanOpen: 1,
        tier: "2",
        summary: "Same numerical sequence in all three suits (Man, Pin, Sou).",
        details: "Example: 456m + 456p + 456s. Worth 2 han closed, drops to 1 han if open (kuisagari).",
        example: "456m 456p 456s 789p 22m",
        keywords: "2 han 1 han open closed mixed triple sequence three colored straight sanshoku",
        unifiedAliases: ["sanshoku", "sanshoku doujun", "mixed triple sequence", "三色同順", "サンショク"]
    },
    {
        id: "yaku-ittsu",
        category: "yaku",
        romaji: "Ikkitsuukan (Ittsu)",
        english: "Pure Straight",
        jp: "一気通貫",
        kana: "イッツー",
        glyph: "貫",
        hanClosed: 2,
        hanOpen: 1,
        tier: "2",
        summary: "123, 456, and 789 sequences all in the same suit.",
        details: "Must form 1-2-3, 4-5-6, and 7-8-9 in one suit (Man, Pin, or Sou). Worth 2 han closed, 1 han open.",
        example: "123s 456s 789s 345m 66p",
        keywords: "2 han 1 han open closed pure straight full straight 1-9 ittsu ikkitsuukan",
        unifiedAliases: ["ittsu", "ikkitsuukan", "pure straight", "一気通貫", "イッツー"]
    },
    {
        id: "yaku-chanta",
        category: "yaku",
        romaji: "Chanta",
        english: "Half Outside Hand",
        jp: "混全帯幺九",
        kana: "チャンタ",
        glyph: "全",
        hanClosed: 2,
        hanOpen: 1,
        tier: "2",
        summary: "Every meld and pair contains at least one terminal (1/9) or honor.",
        details: "Must include at least one sequence (123 or 789) and at least one honor tile. Without honors it upgrades to Junchan (3/2 han); without sequences it upgrades to Honroutou.",
        example: "123m 789p 789s 111z 55z",
        keywords: "2 han 1 han open closed half outside terminal honor chanta",
        unifiedAliases: ["chanta", "half outside", "混全帯幺九", "チャンタ"]
    },
    {
        id: "yaku-toitoi",
        category: "yaku",
        romaji: "Toitoi",
        english: "All Triplets",
        jp: "対々和",
        kana: "トイトイ",
        glyph: "対",
        hanClosed: 2,
        hanOpen: 2,
        tier: "2",
        summary: "Four triplets/quads and a pair (no sequences).",
        details: "Worth 2 han open or closed (if all 4 triplets are concealed, it becomes Suuankou Yakuman!). Stacks well with Yakuhai, Sanankou, and Honitsu.",
        example: "222m 555p 888s 777z 44m",
        keywords: "2 han open closed all triplets pon toitoihou",
        unifiedAliases: ["toitoi", "toitoihou", "all triplets", "対々和", "トイトイ"]
    },
    {
        id: "yaku-sanankou",
        category: "yaku",
        romaji: "Sanankou",
        english: "Three Concealed Triplets",
        jp: "三暗刻",
        kana: "サンアンコウ",
        glyph: "暗",
        hanClosed: 2,
        hanOpen: 2,
        tier: "2",
        summary: "Three triplets or quads formed without calling Pon/open Kan.",
        details: "The 4th meld may be open (Chi/Pon) and this still scores 2 han! Note: completing a shanpon wait by Ron makes that triplet count as open.",
        example: "333m 666p 999s 456m 22p",
        keywords: "2 han open closed three concealed triplets closed pon",
        unifiedAliases: ["sanankou", "three concealed triplets", "三暗刻", "サンアンコウ"]
    },
    {
        id: "yaku-sanshoku-doukou",
        category: "yaku",
        romaji: "Sanshoku Doukou",
        english: "Triple Triplets",
        jp: "三色同刻",
        kana: "サンショクドウコウ",
        glyph: "刻",
        hanClosed: 2,
        hanOpen: 2,
        tier: "2",
        summary: "Three triplets/quads of the same number across all three suits.",
        details: "Example: 555m + 555p + 555s. Worth 2 han open or closed.",
        example: "555m 555p 555s 234s 11z",
        keywords: "2 han open closed triple triplets three colored triplets",
        unifiedAliases: ["sanshoku doukou", "triple triplets", "三色同刻"]
    },
    {
        id: "yaku-sankantsu",
        category: "yaku",
        romaji: "Sankantsu",
        english: "Three Quads",
        jp: "三槓子",
        kana: "サンカンツ",
        glyph: "槓",
        hanClosed: 2,
        hanOpen: 2,
        tier: "2",
        summary: "Hand containing three Kans (open or closed).",
        details: "Any combination of open, added, or closed Kans counts. Worth 2 han open or closed.",
        example: "2222m 5555p 8888s 345p 77z",
        keywords: "2 han open closed three quads three kans kan",
        unifiedAliases: ["sankantsu", "three quads", "三槓子", "サンカンツ"]
    },
    {
        id: "yaku-honroutou",
        category: "yaku",
        romaji: "Honroutou",
        english: "All Terminals & Honors",
        jp: "混老頭",
        kana: "ホンロウトウ",
        glyph: "老",
        hanClosed: 2,
        hanOpen: 2,
        tier: "2",
        summary: "Every tile is a 1, 9, wind, or dragon (always pairs with Toitoi or Chiitoi).",
        details: "Because no sequences are possible, Honroutou is ALWAYS worth at least 4 han total (2 + Toitoi 2, or 2 + Chiitoitsu 2). Without honors it becomes Chinroutou (Yakuman).",
        example: "111m 999p 111s 111z 77z",
        keywords: "2 han 4 han open closed all terminals honors 1 9 honroto",
        unifiedAliases: ["honroutou", "honroto", "all terminals and honors", "混老頭", "ホンロウトウ"]
    },
    {
        id: "yaku-shousangen",
        category: "yaku",
        romaji: "Shousangen",
        english: "Little Three Dragons",
        jp: "小三元",
        kana: "ショウサンゲン",
        glyph: "元",
        hanClosed: 2,
        hanOpen: 2,
        tier: "2",
        summary: "Two dragon triplets/quads plus a pair of the third dragon.",
        details: "Always worth at least 4 han total (Shousangen 2 + 2 Yakuhai dragon triplets = 4 han minimum).",
        example: "555z 666z 77z 234m 678p",
        keywords: "2 han 4 han open closed little three dragons small dragons",
        unifiedAliases: ["shousangen", "little three dragons", "小三元", "ショウサンゲン"]
    },

    // ===================== 3 HAN =====================
    {
        id: "yaku-honitsu",
        category: "yaku",
        romaji: "Honitsu",
        english: "Half Flush",
        jp: "混一色",
        kana: "ホンイツ",
        glyph: "混",
        hanClosed: 3,
        hanOpen: 2,
        tier: "3",
        summary: "Tiles from only ONE numbered suit plus any honor tiles.",
        details: "Worth 3 han closed, 2 han open. Stacks wonderfully with Yakuhai, Toitoi, and Chiitoitsu. Without honors it upgrades to Chinitsu (Full Flush, 6/5 han).",
        example: "123p 456p 789p 666z 11z",
        keywords: "3 han 2 han open closed half flush riichi flush one suit honors",
        unifiedAliases: ["honitsu", "half flush", "riichi flush", "混一色", "ホンイツ"]
    },
    {
        id: "yaku-junchan",
        category: "yaku",
        romaji: "Junchan",
        english: "Fully Outside Hand",
        jp: "純全帯幺九",
        kana: "ジュンチャン",
        glyph: "純",
        hanClosed: 3,
        hanOpen: 2,
        tier: "3",
        summary: "Every meld and pair contains a terminal (1 or 9), with NO honors.",
        details: "Must include at least one sequence (123 or 789) and zero honor tiles. Worth 3 han closed, 2 han open. Replaces Chanta.",
        example: "123m 789m 123p 789s 99s",
        keywords: "3 han 2 han open closed fully outside terminals only no honors junchan",
        unifiedAliases: ["junchan", "fully outside", "純全帯幺九", "ジュンチャン"]
    },
    {
        id: "yaku-ryanpeikou",
        category: "yaku",
        romaji: "Ryanpeikou",
        english: "Twice Pure Double Sequence",
        jp: "二盃口",
        kana: "リャンペーコー",
        glyph: "二",
        hanClosed: 3,
        hanOpen: 0,
        tier: "3",
        summary: "Two sets of identical sequences (closed only).",
        details: "Essentially two Iipeikous in one hand (replaces both Iipeikou and Chiitoitsu — does NOT stack with Chiitoi). Worth 3 han, closed only.",
        example: "234m 234m 567s 567s 88p",
        keywords: "3 han closed twice pure double sequence two iipeikou ryanpeiko",
        unifiedAliases: ["ryanpeikou", "twice pure double sequence", "二盃口", "リャンペーコー"]
    },

    // ===================== 6 HAN =====================
    {
        id: "yaku-chinitsu",
        category: "yaku",
        romaji: "Chinitsu",
        english: "Full Flush",
        jp: "清一色",
        kana: "チンイツ",
        glyph: "清",
        hanClosed: 6,
        hanOpen: 5,
        tier: "6",
        summary: "Every single tile in the hand belongs to ONE numbered suit (no honors).",
        details: "Worth 6 han closed (Haneman by itself!) or 5 han open (Mangan by itself!). Replaces Honitsu.",
        example: "123s 345s 567s 888s 22s",
        keywords: "6 han 5 han open closed full flush pure flush riichi flush one suit",
        unifiedAliases: ["chinitsu", "full flush", "pure flush", "riichi flush", "清一色", "チンイツ"]
    },

    // ===================== YAKUMAN =====================
    {
        id: "yaku-kokushi",
        category: "yaku",
        romaji: "Kokushi Musou",
        english: "Thirteen Orphans",
        jp: "国士無双",
        kana: "コクシムソウ",
        glyph: "国",
        hanClosed: 13,
        hanOpen: 0,
        tier: "yakuman",
        summary: "One of each of the 13 terminals & honors + one duplicate (closed only).",
        details: "1m 9m 1p 9p 1s 9s 東 南 西 北 白 發 中 + a second copy of any one of them. Waiting on all 13 tiles (13-wait) is often Double Yakuman! Can rob a closed Kan.",
        example: "19m 19p 19s 1234567z 7z",
        keywords: "yakuman closed thirteen orphans 13 orphans terminals honors kokushi",
        unifiedAliases: ["kokushi", "kokushi musou", "thirteen orphans", "13 orphans", "国士無双", "コクシムソウ"]
    },
    {
        id: "yaku-suuankou",
        category: "yaku",
        romaji: "Suuankou",
        english: "Four Concealed Triplets",
        jp: "四暗刻",
        kana: "スーアンコウ",
        glyph: "四",
        hanClosed: 13,
        hanOpen: 0,
        tier: "yakuman",
        summary: "Four concealed triplets/quads and a pair (closed only).",
        details: "On a shanpon (two-pair) wait you MUST win by Tsumo (Ron makes the last triplet open -> Sanankou + Toitoi). Winning on a single-tile pair wait (Tanki) works on Ron too and is often Double Yakuman!",
        example: "222m 555m 333p 888s 11z",
        keywords: "yakuman closed four concealed triplets tanki suuanko",
        unifiedAliases: ["suuankou", "four concealed triplets", "四暗刻", "スーアンコウ"]
    },
    {
        id: "yaku-daisangen",
        category: "yaku",
        romaji: "Daisangen",
        english: "Big Three Dragons",
        jp: "大三元",
        kana: "ダイサンゲン",
        glyph: "龍",
        hanClosed: 13,
        hanOpen: 13,
        tier: "yakuman",
        summary: "Triplets or quads of all three dragons (White, Green, Red).",
        details: "Works open or closed! Watch out for Pao (liability) rule: feeding the 3rd dragon Pon/Kan makes that player liable if the hand wins.",
        example: "555z 666z 777z 234m 88p",
        keywords: "yakuman open closed big three dragons white green red pao",
        unifiedAliases: ["daisangen", "big three dragons", "大三元", "ダイサンゲン"]
    },
    {
        id: "yaku-shousuushii",
        category: "yaku",
        romaji: "Shousuushii",
        english: "Little Four Winds",
        jp: "小四喜",
        kana: "ショウスーシー",
        glyph: "風",
        hanClosed: 13,
        hanOpen: 13,
        tier: "yakuman",
        summary: "Triplets/quads of three winds plus a pair of the fourth wind.",
        details: "Works open or closed. Upgrades to Daisuushii (Double Yakuman) if all four winds are triplets/quads.",
        example: "111z 222z 333z 44z 456m",
        keywords: "yakuman open closed little four winds small winds",
        unifiedAliases: ["shousuushii", "little four winds", "小四喜"]
    },
    {
        id: "yaku-daisuushii",
        category: "yaku",
        romaji: "Daisuushii",
        english: "Big Four Winds",
        jp: "大四喜",
        kana: "ダイスーシー",
        glyph: "喜",
        hanClosed: 26,
        hanOpen: 26,
        tier: "yakuman",
        summary: "Triplets or quads of all four winds (East, South, West, North).",
        details: "Open or closed. Scored as Double Yakuman in most modern rulesets (Mahjong Soul, Riichi City). Subject to Pao on the 4th wind call.",
        example: "111z 222z 333z 444z 55p",
        keywords: "yakuman double yakuman open closed big four winds",
        unifiedAliases: ["daisuushii", "big four winds", "大四喜"]
    },
    {
        id: "yaku-tsuuiisou",
        category: "yaku",
        romaji: "Tsuuiisou",
        english: "All Honors",
        jp: "字一色",
        kana: "ツーイーソー",
        glyph: "字",
        hanClosed: 13,
        hanOpen: 13,
        tier: "yakuman",
        summary: "Every tile in the hand is a wind or dragon.",
        details: "Works open or closed (either 4 triplets + pair, or 7 distinct honor pairs!). Stacks with Daisangen / Suushii / Suuankou.",
        example: "111z 222z 555z 777z 66z",
        keywords: "yakuman open closed all honors winds dragons tsuiisou",
        unifiedAliases: ["tsuuiisou", "all honors", "字一色", "ツーイーソー"]
    },
    {
        id: "yaku-chinroutou",
        category: "yaku",
        romaji: "Chinroutou",
        english: "All Terminals",
        jp: "清老頭",
        kana: "チンロウトウ",
        glyph: "九",
        hanClosed: 13,
        hanOpen: 13,
        tier: "yakuman",
        summary: "Every tile in the hand is a 1 or 9 (no honors, no simples).",
        details: "Works open or closed. Must be 4 triplets/quads + pair of 1s and 9s.",
        example: "111m 999m 111p 999s 11s",
        keywords: "yakuman open closed all terminals 1 9 chinroto",
        unifiedAliases: ["chinroutou", "all terminals", "清老頭", "チンロウトウ"]
    },
    {
        id: "yaku-ryuuiisou",
        category: "yaku",
        romaji: "Ryuuiisou",
        english: "All Green",
        jp: "緑一色",
        kana: "リューイーソー",
        glyph: "緑",
        hanClosed: 13,
        hanOpen: 13,
        tier: "yakuman",
        summary: "Made only of pure green tiles: 2s, 3s, 4s, 6s, 8s, and Green Dragon (發).",
        details: "Works open or closed. Green Dragon (發) is optional in modern rules (a pure bamboo hand of 23468s also counts!). 1s/5s/7s/9s have red paint so they break All Green.",
        example: "234s 234s 666s 888s 66z",
        keywords: "yakuman open closed all green bamboo souzu hatsu 23468s",
        unifiedAliases: ["ryuuiisou", "all green", "緑一色", "リューイーソー"]
    },
    {
        id: "yaku-chuuren",
        category: "yaku",
        romaji: "Chuuren Poutou",
        english: "Nine Gates",
        jp: "九蓮宝燈",
        kana: "チューレンポウトウ",
        glyph: "蓮",
        hanClosed: 13,
        hanOpen: 0,
        tier: "yakuman",
        summary: "1112345678999 in one suit plus any extra tile of that suit (closed only).",
        details: "Strictly closed (even closed Kan invalidates it). Waiting on all 9 tiles (True Nine Gates / Junsei) is Double Yakuman!",
        example: "1112345678999m 5m",
        keywords: "yakuman double yakuman closed nine gates flush chuuren",
        unifiedAliases: ["chuuren", "chuuren poutou", "nine gates", "九蓮宝燈"]
    },
    {
        id: "yaku-suukantsu",
        category: "yaku",
        romaji: "Suukantsu",
        english: "Four Quads",
        jp: "四槓子",
        kana: "スーカンツ",
        glyph: "槓",
        hanClosed: 13,
        hanOpen: 13,
        tier: "yakuman",
        summary: "Hand with four Kans (open or closed) and a pair.",
        details: "Works open or closed. One of the rarest yakuman—if two different players declare 4 Kans total, the hand is usually an abortive draw (Suukaikan).",
        example: "1111m 4444p 7777s 6666z 22m",
        keywords: "yakuman open closed four quads four kans",
        unifiedAliases: ["suukantsu", "four quads", "四槓子"]
    },
    {
        id: "yaku-tenhou",
        category: "yaku",
        romaji: "Tenhou / Chiihou",
        english: "Blessing of Heaven / Earth",
        jp: "天和 / 地和",
        kana: "テンホウ チイホウ",
        glyph: "天",
        hanClosed: 13,
        hanOpen: 0,
        tier: "yakuman",
        summary: "Win on your initial 14-tile deal (Dealer = Tenhou) or first draw (Non-dealer = Chiihou).",
        details: "Must happen before any player makes a call (Chi, Pon, Kan). Pure luck yakuman!",
        example: "",
        keywords: "yakuman closed blessing of heaven earth first draw dealer tenhou chiihou",
        unifiedAliases: ["tenhou", "chiihou", "blessing of heaven", "blessing of earth", "天和", "地和"]
    },

    // ===================== SPECIAL & SCORING =====================
    {
        id: "yaku-nagashi",
        category: "special",
        romaji: "Nagashi Mangan",
        english: "Terminal/Honor Discards",
        jp: "流し満貫",
        kana: "ナガシマンガン",
        glyph: "流",
        hanClosed: 5,
        hanOpen: 5,
        tier: "special",
        summary: "Reach exhaustive draw with ONLY terminals/honors in your discards, none called.",
        details: "Paid as a Mangan Tsumo (8,000 non-dealer / 12,000 dealer), even if your hand is not in tenpai! Cancelled if anyone calls any of your discards.",
        example: "1m 9m 1p 9p 1s 9s 1z 2z 3z 4z 5z 6z 7z",
        keywords: "special mangan draw discards terminals honors nagashi",
        unifiedAliases: ["nagashi mangan", "流し満貫"]
    },
    {
        id: "yaku-scoring",
        category: "special",
        romaji: "Limit Hands (Score Table)",
        english: "Mangan → Yakuman Points",
        jp: "点数表",
        kana: "マンガン ハネマン バイマン",
        glyph: "点",
        hanClosed: 0,
        hanOpen: 0,
        tier: "special",
        summary: "Mangan 8k/12k · Haneman 12k/18k · Baiman 16k/24k · Sanbaiman 24k/36k · Yakuman 32k/48k",
        details: "Non-dealer / Dealer Ron: Mangan (5 han, or 4h/40f, 3h/70f) = 8,000 / 12,000 · Haneman (6–7 han) = 12,000 / 18,000 · Baiman (8–10 han) = 16,000 / 24,000 · Sanbaiman (11–12 han) = 24,000 / 36,000 · Yakuman (13+ Kazoe) = 32,000 / 48,000.",
        example: "",
        keywords: "score points table mangan haneman baiman sanbaiman kazoe yakuman limit",
        unifiedAliases: ["mangan", "haneman", "baiman", "sanbaiman", "kazoe yakuman"]
    },

    // ===================== RULES & TERMINOLOGY GLOSSARY =====================
    {
        id: "term-furiten",
        category: "term",
        romaji: "Furiten",
        english: "Sacred Discard Restriction",
        jp: "振聴",
        kana: "フリテン",
        glyph: "振",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Cannot win by Ron if any of your winning tiles is in your own discards (Tsumo still works!).",
        details: "Three forms: (1) Permanent — any tile that completes your hand (even with 0 yaku!) is in your discard pond; (2) Temporary — you passed on a winning discard until your next discard; (3) Riichi Furiten — passing on a win after declaring Riichi makes you permanently Furiten for the rest of the hand.",
        example: "",
        keywords: "term rule furiten ron tsumo discard pass restriction",
        unifiedAliases: ["furiten", "振聴", "フリテン"]
    },
    {
        id: "term-kuikae",
        category: "term",
        romaji: "Kuikae",
        english: "Swap-Calling Ban",
        jp: "喰い替え",
        kana: "クイカエ",
        glyph: "喰",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Cannot discard the exact same tile you just called (or the opposite end of a Chi) on the same turn.",
        details: "Example: if you Chi 4m with 56m, you cannot immediately discard 4m OR 7m on that same turn (next turn is fine). Prevents stalling/passing turns with free calls.",
        example: "456m 7m",
        keywords: "term rule kuikae swap call chi pon discard ban",
        unifiedAliases: ["kuikae", "喰い替え", "クイカエ"]
    },
    {
        id: "term-pao",
        category: "term",
        romaji: "Pao (Sekinin Barai)",
        english: "Liability Rule",
        jp: "包 / 責任払い",
        kana: "パオ",
        glyph: "包",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Feeding the confirming call of Daisangen, Daisuushii, or Suukantsu makes you liable for the Yakuman.",
        details: "If you discard the 3rd dragon (for Daisangen) or 4th wind (for Daisuushii) and they call Pon/Kan: on Tsumo you pay 100% alone; on another player's Ron you split 50/50 with the deal-in player.",
        example: "555z 666z 777z",
        keywords: "term rule pao liability sekinin barai daisangen daisuushii",
        unifiedAliases: ["pao", "sekinin barai", "責任払い"]
    },
    {
        id: "term-waits",
        category: "term",
        romaji: "Wait Shapes (Machi)",
        english: "Ryanmen · Kanchan · Penchan · Shanpon · Tanki",
        jp: "待ち",
        kana: "リャンメン カンチャン ペンチャン シャンポン タンキ",
        glyph: "待",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Two-sided (8 tiles) · Closed/Middle (4) · Edge (4) · Dual-Pair (4) · Single Pair (3).",
        details: "Ryanmen (45 → 3/6, 0 fu, required for Pinfu) · Kanchan (46 → 5, +2 fu) · Penchan (12 → 3 or 89 → 7, +2 fu) · Shanpon (44 88 → 4/8, 0 fu) · Tanki (7 → 7, +2 fu).",
        example: "45m 46p 12s 88p 77z",
        keywords: "term wait machi ryanmen kanchan penchan shanpon tanki two sided edge middle pair",
        unifiedAliases: ["ryanmen", "kanchan", "penchan", "shanpon", "tanki", "wait shapes"]
    },
    {
        id: "term-kuisagari",
        category: "term",
        romaji: "Kuisagari",
        english: "Open Hand −1 Han Penalty",
        jp: "食い下がり",
        kana: "クイサガリ",
        glyph: "下",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Six yaku lose 1 han when your hand is open: Sanshoku Doujun, Ittsu, Chanta, Junchan, Honitsu, Chinitsu.",
        details: "Closed → Open values: Sanshoku Doujun (2→1), Ittsu (2→1), Chanta (2→1), Junchan (3→2), Honitsu (3→2), Chinitsu (6→5). Closed-only yaku (Riichi, Pinfu, Iipeikou, Chiitoi, Ryanpeikou) become invalid when open.",
        example: "",
        keywords: "term rule kuisagari open hand minus 1 han penalty drop",
        unifiedAliases: ["kuisagari", "食い下がり"]
    },
    {
        id: "term-dora",
        category: "term",
        romaji: "Dora / Akadora / Ura Dora",
        english: "Bonus Han (Not a Yaku!)",
        jp: "ドラ",
        kana: "ドラ アカドラ ウラドラ",
        glyph: "宝",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Each Dora adds +1 han on win, but CANNOT fulfill the 1-yaku requirement to win.",
        details: "Indicator wraps: 1→2…9→1; Winds 東→南→西→北→東; Dragons 白→發→中→白. Akadora = red 5s (+1 han each). Ura Dora = flipped under the indicator only if you win with Riichi.",
        example: "5m 5p 5s 5z 6z 7z",
        keywords: "term rule dora akadora uradora kan dora indicator red five bonus han",
        unifiedAliases: ["akadora", "ura dora", "uradora", "dora indicator"]
    },
    {
        id: "term-suji-kabe",
        category: "term",
        romaji: "Suji & Kabe",
        english: "Defensive Tile Reading",
        jp: "筋 / 壁",
        kana: "スジ カベ",
        glyph: "筋",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Suji pairs (1-4-7, 2-5-8, 3-6-9) block ryanmen waits; Kabe (4 visible tiles) blocks sequences through them.",
        details: "If an opponent discarded 4m, they cannot Ron 1m or 7m on a ryanmen wait without being Furiten (still beware Kanchan/Penchan/Shanpon/Tanki!). If all four 3p are visible (No Chance / Kabe), 1p and 2p cannot complete a 123p/234p sequence.",
        example: "147m 258p 369s",
        keywords: "term defense suji kabe no chance safe tile furiten reading",
        unifiedAliases: ["suji", "kabe", "no chance"]
    },
    {
        id: "term-fu",
        category: "term",
        romaji: "Fu Basics (Minipoints)",
        english: "How Hand Fu Adds Up",
        jp: "符計算",
        kana: "フケイサン",
        glyph: "符",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Base 20 fu (+10 closed Ron, +2 Tsumo) + melds/pair/wait, rounded UP to nearest 10.",
        details: "Shortcuts: Chiitoitsu = always 25 fu · Pinfu Tsumo = 20 fu · Pinfu Ron = 30 fu · Open Pinfu-shape Ron = 30 fu. Triplets: Simple open 2 / closed 4; Terminal/Honor open 4 / closed 8 (Kans ×4). Value pair = +2, Kanchan/Penchan/Tanki wait = +2.",
        example: "",
        keywords: "term score fu minipoints calculation 20 25 30 40 counting",
        unifiedAliases: ["fu calculation", "minipoints", "符計算"]
    },
    {
        id: "term-abortive",
        category: "term",
        romaji: "Abortive Draws",
        english: "Kyuushu · Suufon · Suucha · Suukaikan",
        jp: "途中流局",
        kana: "キュウシュキュウハイ スウフォンレンダ",
        glyph: "流",
        hanClosed: 0,
        hanOpen: 0,
        tier: "term",
        summary: "Mid-hand draws that reset the round (dealer keeps seat + adds a Honba counter).",
        details: "Kyuushu Kyuuhai: 9+ distinct terminals/honors on uninterrupted first turn · Suufon Renda: all 4 players discard the same wind on turn 1 · Suucha Riichi: all 4 players declare Riichi · Suukaikan: 4 Kans called by 2+ players.",
        example: "19m 19p 19s 123z",
        keywords: "term rule abortive draw kyuushu kyuuhai nine terminals suufon renda suucha riichi suukaikan",
        unifiedAliases: ["kyuushu kyuuhai", "suufon renda", "suucha riichi", "suukaikan", "abortive draw"]
    }
];

function roundUp100(n) {
    return Math.ceil(n / 100) * 100;
}

function fmtPts(n) {
    return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
}

// Pure scoring-chart lookup: "3 han 40 fu", "4h 30f", "3 40", "5 han", "13h"
function evaluateScoreQuery(rawQuery, explicitMode) {
    if (!rawQuery)
        return null;
    var q = rawQuery.trim().toLowerCase();

    var han = -1;
    var fu = -1;

    // 1. Explicit han + fu: "3 han 40 fu", "4h 30f", "3h40f"
    var mFull = q.match(/^(\d{1,2})\s*(?:han|h)\s*[,/]?\s*(\d{2,3})\s*(?:fu|f)?$/);
    if (mFull) {
        han = parseInt(mFull[1], 10);
        fu = parseInt(mFull[2], 10);
    } else if (explicitMode) {
        // 2. Shorthand inside `mj ` mode: "3 40" or "4/30"
        var mShort = q.match(/^(\d{1,2})(?:\s*[,/]\s*|\s+)(\d{2,3})$/);
        if (mShort) {
            han = parseInt(mShort[1], 10);
            fu = parseInt(mShort[2], 10);
        } else {
            // 3. Han only for limit hands or default 30 fu: "5 han", "6h", "4 han"
            var mHanOnly = q.match(/^(\d{1,2})\s*(?:han|h)$/);
            if (mHanOnly) {
                han = parseInt(mHanOnly[1], 10);
                fu = (han >= 5) ? 0 : 30;
            }
        }
    }

    if (han < 1 || han > 26)
        return null;

    // Validate fu for sub-mangan hands
    if (han < 5) {
        if (fu === 0)
            fu = 30;
        if (fu !== 20 && fu !== 25 && (fu < 30 || fu > 110 || fu % 10 !== 0))
            return null;
    }

    var label = "";
    var base = 0;

    if (han >= 13) {
        var mult = han >= 26 ? 2 : 1;
        label = mult === 2 ? "Double Yakuman" : "Yakuman";
        base = 8000 * mult;
    } else if (han >= 11) {
        label = "Sanbaiman";
        base = 6000;
    } else if (han >= 8) {
        label = "Baiman";
        base = 4000;
    } else if (han >= 6) {
        label = "Haneman";
        base = 3000;
    } else if (han === 5) {
        label = "Mangan";
        base = 2000;
    } else {
        base = fu * Math.pow(2, 2 + han);
        if (base >= 2000) {
            base = 2000;
            label = "Mangan";
        }
    }

    var koRon = roundUp100(base * 4);
    var koTsumoKo = roundUp100(base);
    var koTsumoOya = roundUp100(base * 2);
    var oyaRon = roundUp100(base * 6);
    var oyaTsumo = roundUp100(base * 2);

    var specStr = (han >= 5) ? (han + " Han") : (han + " Han " + fu + " Fu");
    var title = specStr + (label ? ("  ·  " + label) : "");
    var subtitle = "Non-dealer " + fmtPts(koRon) + " (" + fmtPts(koTsumoKo) + "/" + fmtPts(koTsumoOya) + ")  ·  Dealer " + fmtPts(oyaRon) + " (" + fmtPts(oyaTsumo) + " all)";
    var details = "Non-dealer (Ko): Ron " + fmtPts(koRon) + "  |  Tsumo " + fmtPts(koTsumoKo) + " / " + fmtPts(koTsumoOya)
        + "\nDealer (Oya):      Ron " + fmtPts(oyaRon) + "  |  Tsumo " + fmtPts(oyaTsumo) + " all";
    if (han === 1 && fu === 20)
        details += "\nNote: 1 han 20 fu cannot occur in standard Riichi (Pinfu Tsumo is at least 2 han).";
    else if (han === 1 && fu === 25)
        details += "\nNote: 25 fu is Chiitoitsu (minimum 2 han).";

    return {
        item: {
            id: "mj-score-" + han + "-" + fu,
            category: "score",
            romaji: title,
            english: "Score Chart",
            jp: "点数",
            kana: "",
            glyph: "点",
            hanClosed: han,
            hanOpen: han,
            tier: han >= 13 ? "yakuman" : (han >= 6 ? "6" : (han >= 5 ? "3" : (han >= 2 ? "2" : "1"))),
            summary: subtitle,
            details: details,
            example: ""
        },
        score: 9900,
        order: -1,
        badge: label ? label.toUpperCase() : (fmtPts(koRon) + " / " + fmtPts(oyaRon)),
        tileGroups: [],
        copyValue: title + " — " + subtitle
    };
}

function hanBadge(item) {
    if (item.category === "term")
        return "RULE";
    if (item.id === "yaku-scoring")
        return "POINTS";
    if (item.id === "yaku-nagashi")
        return "MANGAN";
    if (item.hanClosed >= 26)
        return "2x YAKUMAN";
    if (item.hanClosed >= 13)
        return item.hanOpen > 0 ? "YAKUMAN" : "YAKUMAN · Closed";
    if (item.hanOpen === 0)
        return item.hanClosed + " han · Closed";
    if (item.hanOpen === item.hanClosed)
        return item.hanClosed + " han · Open/Closed";
    return item.hanClosed + " han · " + item.hanOpen + " open";
}

function parseTileGroups(exampleStr) {
    if (!exampleStr)
        return [];
    var rawGroups = exampleStr.trim().split(/\s+/);
    var groups = [];
    for (var g = 0; g < rawGroups.length; g++) {
        var token = rawGroups[g];
        var digits = [];
        var tiles = [];
        for (var i = 0; i < token.length; i++) {
            var ch = token[i];
            if (ch >= "0" && ch <= "9") {
                digits.push(ch);
            } else if (ch === "m" || ch === "p" || ch === "s" || ch === "z") {
                for (var d = 0; d < digits.length; d++) {
                    var num = digits[d];
                    if (ch === "z") {
                        var h = HONOR_LABELS[num] || { label: "?", suit: "wind" };
                        tiles.push({ label: h.label, suit: h.suit });
                    } else {
                        tiles.push({ label: num + ch, suit: ch });
                    }
                }
                digits = [];
            }
        }
        if (tiles.length > 0)
            groups.push(tiles);
    }
    return groups;
}

function copySummary(item) {
    return item.romaji + " (" + item.english + " / " + item.jp + ") [" + hanBadge(item) + "] — " + item.summary;
}

function scoreItem(query, item, explicitMode) {
    if (!query || query.length === 0)
        return explicitMode ? 500 : 0;

    var q = query.toLowerCase().trim();
    var romaji = item.romaji.toLowerCase();
    var english = item.english.toLowerCase();
    var jp = item.jp.toLowerCase();
    var kana = item.kana.toLowerCase();

    // In unified launcher mode (no `mj ` / `yaku ` prefix), only match strong
    // distinctive Mahjong terms so normal app search stays completely clean.
    if (!explicitMode) {
        if (q.length < 3)
            return 0;
        var aliases = item.unifiedAliases || [];
        for (var a = 0; a < aliases.length; a++) {
            var al = aliases[a].toLowerCase();
            if (al === q)
                return 960;
            if (q.length >= 4 && (al.indexOf(q) === 0 || q.indexOf(al) !== -1))
                return 780;
            if (q.length >= 5 && al.indexOf(q) !== -1)
                return 640;
        }
        if (q.indexOf("riichi ") === 0 || q.indexOf("mahjong ") === 0) {
            var sub = q.replace(/^(riichi|mahjong)\s+/, "").trim();
            if (sub.length > 0)
                return scoreItem(sub, item, true);
        }
        return 0;
    }

    // Explicit `mj ` / `yaku ` mode: full multi-word + tag + fuzzy search
    if (romaji === q || english === q || jp === q || kana === q)
        return 1000;
    if (romaji.indexOf(q) === 0 || english.indexOf(q) === 0)
        return 880;
    if (jp.indexOf(q) !== -1 || kana.indexOf(q) !== -1)
        return 860;

    var combined = romaji + " " + english + " " + jp + " " + kana + " " + item.keywords.toLowerCase() + " " + item.summary.toLowerCase();
    if (combined.indexOf(q) !== -1)
        return 720;

    var words = q.split(/\s+/);
    if (words.length > 1) {
        var allHit = true;
        for (var w = 0; w < words.length; w++) {
            if (words[w] && combined.indexOf(words[w]) === -1) {
                allHit = false;
                break;
            }
        }
        if (allHit)
            return 650;
    }

    var target = romaji + " " + english;
    var qi = 0;
    for (var ti = 0; ti < target.length && qi < q.length; ti++) {
        if (target[ti] === q[qi])
            qi++;
    }
    if (qi === q.length)
        return 260;

    return 0;
}

function search(query, explicitMode, maxResults) {
    var out = [];

    // 1. Direct Han + Fu scoring chart calculation (e.g. "3 han 40 fu", "4h 30f")
    var scoreHit = evaluateScoreQuery(query, explicitMode);
    if (scoreHit)
        out.push(scoreHit);

    // 2. Yaku, limit hands, and rules/terminology entries
    for (var i = 0; i < YAKU.length; i++) {
        var item = YAKU[i];
        var sc = scoreItem(query, item, explicitMode);
        if (sc > 0) {
            out.push({
                item: item,
                score: sc,
                order: i,
                badge: hanBadge(item),
                tileGroups: parseTileGroups(item.example),
                copyValue: copySummary(item)
            });
        }
    }

    out.sort(function(a, b) {
        if (b.score !== a.score)
            return b.score - a.score;
        return a.order - b.order;
    });

    if (maxResults && out.length > maxResults)
        return out.slice(0, maxResults);
    return out;
}
