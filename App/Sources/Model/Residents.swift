import Foundation

/// おみやげの種類（絵の形が変わる）
enum GiftKind: String, Codable, Sendable, CaseIterable {
    case flower, shell, fish, fruit, bread, tool, jar, star
}

struct Gift: Sendable, Identifiable, Hashable {
    var id: String
    var ja: String
    var en: String
    var kind: GiftKind
    var color: UInt32
    var name: String { Lang.isJapanese ? ja : en }
}

struct Resident: Sendable, Identifiable {
    var id: Int
    var ja: String
    var en: String
    var roleJa: String
    var roleEn: String
    /// 屋根の色
    var roof: UInt32
    /// 受け取ったときの一言（日本語, 英語）
    var lines: [(String, String)]
    var gifts: [Gift]

    var name: String { Lang.isJapanese ? ja : en }
    var role: String { Lang.isJapanese ? roleJa : roleEn }
    var islet: Int { World.islet(ofResident: id) }
    var home: Cell { World.house(of: id) }

    func line(_ n: Int) -> String {
        let l = lines[((n % lines.count) + lines.count) % lines.count]
        return Lang.isJapanese ? l.0 : l.1
    }
}

enum Islets {
    static func name(_ id: Int) -> String {
        let names: [(String, String)] = [
            ("ルリ島", "Ruri Island"),
            ("灯台の小島", "Lighthouse Islet"),
            ("畑の小島", "Farm Islet"),
            ("漁港の小島", "Harbor Islet"),
            ("森の小島", "Grove Islet"),
            ("貝の小島", "Shell Islet"),
            ("果樹の小島", "Orchard Islet"),
            ("星見の小島", "Stargazer Islet"),
            ("花の小島", "Blossom Islet"),
        ]
        let n = names[max(0, min(names.count - 1, id))]
        return Lang.isJapanese ? n.0 : n.1
    }
}

enum Residents {
    static func get(_ id: Int) -> Resident { all[id] }

    private static func g(_ id: String, _ ja: String, _ en: String, _ kind: GiftKind, _ color: UInt32) -> Gift {
        Gift(id: id, ja: ja, en: en, kind: kind, color: color)
    }

    static let all: [Resident] = [
        Resident(id: 0, ja: "マリナ", en: "Marina", roleJa: "パン屋", roleEn: "Baker", roof: 0xF2994A,
                 lines: [("焼きたての前に届いた！", "Right before the bread came out!"), ("粉の注文書ね、ありがとう", "My flour order, thank you!"), ("明日はメロンパンを焼くよ", "Melon buns tomorrow, come by!")],
                 gifts: [g("a1", "ヤシの実パン", "Coconut bun", .bread, 0xE0A458), g("a2", "塩のバゲット", "Sea-salt baguette", .bread, 0xD08C3C), g("a3", "パン屋の麺棒", "Baker's rolling pin", .tool, 0xB7835A)]),
        Resident(id: 1, ja: "トマス", en: "Tomas", roleJa: "釣り人", roleEn: "Angler", roof: 0x2F80ED,
                 lines: [("新しい釣り針だ、助かる", "New hooks! Just what I needed."), ("今朝は青い魚が三匹", "Three blue fish this morning."), ("潮の表を待ってたんだ", "Been waiting for the tide chart.")],
                 gifts: [g("b1", "ルリハタ", "Azure grouper", .fish, 0x3D8FD8), g("b2", "手作りの浮き", "Hand-carved float", .tool, 0xE5533D), g("b3", "しましまベラ", "Striped wrasse", .fish, 0xF2C14E)]),
        Resident(id: 2, ja: "ルル", en: "Lulu", roleJa: "花屋", roleEn: "Florist", roof: 0xEB5C9B,
                 lines: [("種の袋！春が楽しみ", "Seeds! I can't wait for spring."), ("ハイビスカスが咲いたよ", "My hibiscus just bloomed."), ("お礼に一輪どうぞ", "Take a flower, as thanks.")],
                 gifts: [g("c1", "ハイビスカス", "Hibiscus", .flower, 0xE84A5F), g("c2", "プルメリア", "Plumeria", .flower, 0xF6E27F), g("c3", "花の香りの瓶", "Jar of petals", .jar, 0xF4A6C1)]),
        Resident(id: 3, ja: "ゴンじい", en: "Grandpa Gon", roleJa: "元船長", roleEn: "Retired captain", roof: 0x27AE60,
                 lines: [("昔の仲間からの手紙じゃ", "A letter from my old crew!"), ("今日は風がいいのう", "Fine wind today, isn't it?"), ("港の話を聞いていくか", "Stay for a sea story?")],
                 gifts: [g("d1", "古い羅針盤", "Old compass", .tool, 0xC9A227), g("d2", "瓶の中の船", "Ship in a bottle", .jar, 0x6FB7C9), g("d3", "船長の貝", "Captain's conch", .shell, 0xF0B48A)]),
        Resident(id: 4, ja: "ミオ", en: "Mio", roleJa: "小学生", roleEn: "Schoolkid", roof: 0xF2C94C,
                 lines: [("ペンフレンドからだ！", "From my pen pal!"), ("宿題、手伝ってくれる？", "Help with my homework?"), ("貝がら、見せてあげる", "Want to see my shells?")],
                 gifts: [g("e1", "ガラスのおはじき", "Sea glass marbles", .jar, 0x7FD1C7), g("e2", "さくら貝", "Pink tellin shell", .shell, 0xF7B6C8), g("e3", "ミオの星の砂", "Mio's star sand", .star, 0xF2D16B)]),
        Resident(id: 5, ja: "ハル", en: "Hal", roleJa: "大工", roleEn: "Carpenter", roof: 0x9B6B43,
                 lines: [("くぎの注文、待ってた", "The nails I ordered!"), ("次は橋を直しに行くよ", "Off to fix a bridge next."), ("いい木が入ったんだ", "Got some lovely timber in.")],
                 gifts: [g("f1", "大工のかんな", "Carpenter's plane", .tool, 0xA9744F), g("f2", "流木の小鳥", "Driftwood bird", .tool, 0xC7A27C), g("f3", "木の実のつぼ", "Nut jar", .jar, 0x8D6E4A)]),
        Resident(id: 6, ja: "サンゴ", en: "Sango", roleJa: "画家", roleEn: "Painter", roof: 0x9B51E0,
                 lines: [("絵の具の青が切れてたの", "I'd just run out of blue!"), ("今日の海、描きたい色", "Today's sea is the perfect color."), ("展覧会のお知らせ？", "An invite to a gallery?")],
                 gifts: [g("g1", "サンゴのかけら", "Coral piece", .shell, 0xF08A7E), g("g2", "海色の絵の具", "Sea-blue paint", .jar, 0x2BB3A3), g("g3", "夕焼けの絵はがき", "Sunset postcard", .star, 0xF39C6B)]),
        Resident(id: 7, ja: "ポポ", en: "Popo", roleJa: "喫茶店", roleEn: "Café owner", roof: 0xE5533D,
                 lines: [("豆が届いた、一杯どう？", "Beans are here, have a cup?"), ("今日のケーキはマンゴー", "Mango cake today."), ("常連さんの手紙だ", "A note from a regular.")],
                 gifts: [g("h1", "マンゴータルト", "Mango tart", .bread, 0xF5A623), g("h2", "珈琲豆の瓶", "Coffee bean jar", .jar, 0x6B4226), g("h3", "ヤシの葉のコースター", "Palm-leaf coaster", .tool, 0x7BAE5A)]),
        Resident(id: 8, ja: "ノア", en: "Noah", roleJa: "灯台守", roleEn: "Lighthouse keeper", roof: 0xEB5757,
                 lines: [("ランプの芯、ありがたい", "Lamp wicks, thank goodness."), ("ここまで来てくれたのか", "You came all this way!"), ("今夜も灯りをともすよ", "The light stays on tonight.")],
                 gifts: [g("i1", "灯台のレンズ", "Lighthouse lens", .star, 0xF7E08A), g("i2", "霧笛のミニチュア", "Tiny foghorn", .tool, 0xB8C4CC), g("i3", "夜光貝", "Glow shell", .shell, 0x9AD9CF)]),
        Resident(id: 9, ja: "ウメ", en: "Ume", roleJa: "農家", roleEn: "Farmer", roof: 0x6FCF97,
                 lines: [("新しい鍬が来た！", "My new hoe is here!"), ("パイナップルが甘いよ", "The pineapples are sweet."), ("雨の知らせはまだかね", "Any news of rain?")],
                 gifts: [g("j1", "パイナップル", "Pineapple", .fruit, 0xF2C94C), g("j2", "さつまいも", "Sweet potato", .fruit, 0xB0517C), g("j3", "麦わらの鍬", "Straw-tied hoe", .tool, 0xC9A66B)]),
        Resident(id: 10, ja: "ケン", en: "Ken", roleJa: "養蜂家", roleEn: "Beekeeper", roof: 0xF2B705,
                 lines: [("ミツバチの本だ、うれしい", "A bee book, wonderful!"), ("今年の蜜は花の味", "This year's honey tastes of flowers."), ("ハチは君を覚えてるよ", "The bees remember you.")],
                 gifts: [g("k1", "島の蜂蜜", "Island honey", .jar, 0xF2A900), g("k2", "蜜ろうのろうそく", "Beeswax candle", .star, 0xF5DA81), g("k3", "ひまわり", "Sunflower", .flower, 0xF7C531)]),
        Resident(id: 11, ja: "イサナ", en: "Isana", roleJa: "漁師", roleEn: "Fisher", roof: 0x2D9CDB,
                 lines: [("網の糸、待ってたよ", "Net twine, at last!"), ("帰りに魚を持っていきな", "Take a fish on your way."), ("沖はまだ荒れてる", "The open sea's still rough.")],
                 gifts: [g("l1", "カツオ", "Skipjack", .fish, 0x4A6FA5), g("l2", "網のうき玉", "Glass net float", .jar, 0x5FB8B0), g("l3", "タカラガイ", "Cowrie", .shell, 0xE9C46A)]),
        Resident(id: 12, ja: "モリー", en: "Molly", roleJa: "木こり", roleEn: "Woodcutter", roof: 0x219653,
                 lines: [("斧の研ぎ石だ！", "A whetstone for my axe!"), ("森は今日も静か", "The grove is quiet today."), ("切り株でひと休みしな", "Rest on a stump a while.")],
                 gifts: [g("m1", "どんぐりの帽子", "Acorn cap", .fruit, 0x9C6B30), g("m2", "木こりの斧", "Woodcutter's axe", .tool, 0x8E9AAF), g("m3", "森のきのこ", "Grove mushroom", .fruit, 0xD9534F)]),
        Resident(id: 13, ja: "ソラ", en: "Sora", roleJa: "鳥の観察", roleEn: "Birdwatcher", roof: 0x56CCF2,
                 lines: [("双眼鏡のレンズだ", "Binocular lenses!"), ("白い鳥が渡ってきたよ", "The white birds are back."), ("羽根を一枚どうぞ", "Have a feather.")],
                 gifts: [g("n1", "青い羽根", "Blue feather", .flower, 0x5DADE2), g("n2", "鳥の巣箱", "Birdhouse", .tool, 0xC08552), g("n3", "空色の卵の殻", "Sky-blue eggshell", .shell, 0xA9DFEF)]),
        Resident(id: 14, ja: "パール", en: "Pearl", roleJa: "貝細工", roleEn: "Shell crafter", roof: 0xF4A6C1,
                 lines: [("細い針金、助かる", "Fine wire, how kind!"), ("この貝で首飾りを作るの", "This one's for a necklace."), ("光にかざしてみて", "Hold it up to the light.")],
                 gifts: [g("o1", "真珠", "Pearl", .shell, 0xF3EEE7), g("o2", "貝の首飾り", "Shell necklace", .shell, 0xF6C6A8), g("o3", "虹色の貝", "Rainbow shell", .shell, 0xB9A7E0)]),
        Resident(id: 15, ja: "ナギ", en: "Nagi", roleJa: "潜り手", roleEn: "Diver", roof: 0x0E7C86,
                 lines: [("新しい水中めがね！", "New goggles!"), ("海の底で星を見たよ", "Saw a starfish city down there."), ("潮が引いたら潜るね", "Diving at low tide.")],
                 gifts: [g("p1", "ヒトデ", "Starfish", .star, 0xF28C38), g("p2", "クマノミ", "Clownfish", .fish, 0xF57C2B), g("p3", "海の宝箱", "Sea treasure box", .tool, 0xB08D57)]),
        Resident(id: 16, ja: "アンズ", en: "Anzu", roleJa: "果樹園", roleEn: "Orchard keeper", roof: 0xF2994A,
                 lines: [("はしごの部品だ", "Ladder parts!"), ("マンゴーが色づいたよ", "The mangoes are blushing."), ("味見していって", "Have a taste.")],
                 gifts: [g("q1", "マンゴー", "Mango", .fruit, 0xF6A821), g("q2", "パパイヤ", "Papaya", .fruit, 0xF28C38), g("q3", "果物かご", "Fruit basket", .tool, 0xC49A6C)]),
        Resident(id: 17, ja: "ジャム", en: "Jam", roleJa: "ジャム屋", roleEn: "Jam maker", roof: 0xC0392B,
                 lines: [("瓶のふたが届いた", "Jar lids, perfect timing."), ("今日はグァバを煮てる", "Guava's on the stove."), ("一瓶持っていきな", "Take a jar home.")],
                 gifts: [g("r1", "グァバのジャム", "Guava jam", .jar, 0xE74C6F), g("r2", "パッションフルーツ", "Passion fruit", .fruit, 0x8E44AD), g("r3", "ジャムのクッキー", "Jam cookie", .bread, 0xD4A373)]),
        Resident(id: 18, ja: "ココ", en: "Coco", roleJa: "ヤギ飼い", roleEn: "Goatherd", roof: 0xF7F1E3,
                 lines: [("ヤギの鈴だ、かわいい", "A goat bell, so cute!"), ("ミルクがたくさん取れた", "Plenty of milk today."), ("ヤギが手紙を食べかけたよ", "A goat nearly ate a letter.")],
                 gifts: [g("s1", "ヤギのチーズ", "Goat cheese", .bread, 0xF3E3B5), g("s2", "真鍮の鈴", "Brass bell", .tool, 0xD4A82E), g("s3", "クローバー", "Clover", .flower, 0x57A773)]),
        Resident(id: 19, ja: "ステラ", en: "Stella", roleJa: "天文学者", roleEn: "Astronomer", roof: 0x34495E,
                 lines: [("星図の続きだ！", "The next star chart!"), ("今夜は流れ星が多いよ", "Lots of shooting stars tonight."), ("望遠鏡、のぞいてく？", "Peek through my telescope?")],
                 gifts: [g("t1", "流れ星のかけら", "Star fragment", .star, 0xF7DC6F), g("t2", "小さな望遠鏡", "Pocket telescope", .tool, 0x5D6D7E), g("t3", "月の石", "Moonstone", .star, 0xD6EAF8)]),
        Resident(id: 20, ja: "ヨル", en: "Yoru", roleJa: "詩人", roleEn: "Poet", roof: 0x5B4B8A,
                 lines: [("詩の返事が来た", "A reply to my poem!"), ("波の音で一句", "A verse for the waves."), ("言葉は手紙が運ぶんだ", "Letters carry words best.")],
                 gifts: [g("u1", "詩のしおり", "Poem bookmark", .star, 0xC39BD3), g("u2", "インクの瓶", "Ink bottle", .jar, 0x283593), g("u3", "夜咲く花", "Night bloom", .flower, 0xE8DAEF)]),
        Resident(id: 21, ja: "リリィ", en: "Lily", roleJa: "庭師", roleEn: "Gardener", roof: 0xF06292,
                 lines: [("剪定ばさみ、ありがとう", "Pruning shears, thank you!"), ("バラのアーチができたよ", "The rose arch is done."), ("花の名前、覚えてる？", "Remember all their names?")],
                 gifts: [g("v1", "島のバラ", "Island rose", .flower, 0xE75480), g("v2", "じょうろ", "Watering can", .tool, 0x6FA8DC), g("v3", "ラベンダー", "Lavender", .flower, 0xA68BD1)]),
        Resident(id: 22, ja: "ハナ", en: "Hana", roleJa: "香り屋", roleEn: "Perfumer", roof: 0xBB6BD9,
                 lines: [("小瓶が届いたわ", "My little bottles are here."), ("今日の香りは潮風", "Today's scent is sea breeze."), ("手首に一滴どうぞ", "A drop on your wrist?")],
                 gifts: [g("w1", "潮風の香水", "Sea-breeze perfume", .jar, 0x7EC8E3), g("w2", "ジャスミン", "Jasmine", .flower, 0xFFF4C2), g("w3", "香り石", "Scent stone", .shell, 0xD7BDE2)]),
        Resident(id: 23, ja: "オリーブ", en: "Olive", roleJa: "お茶屋", roleEn: "Tea maker", roof: 0x7BAE5A,
                 lines: [("茶葉の缶だ、うれしい", "Tea tins, lovely!"), ("レモングラスが育ったよ", "The lemongrass is tall now."), ("一服していきなさい", "Stay for a cup.")],
                 gifts: [g("x1", "レモングラス茶", "Lemongrass tea", .jar, 0xC5D86D), g("x2", "ハイビスカス茶", "Hibiscus tea", .jar, 0xC0392B), g("x3", "急須", "Teapot", .tool, 0x7B8D8E)]),
    ]

    static var allGifts: [Gift] { all.flatMap(\.gifts) }
}
