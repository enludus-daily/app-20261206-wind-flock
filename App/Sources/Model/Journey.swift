import Foundation

struct SeededRandom: Sendable {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
    mutating func double() -> Double { Double(next() >> 11) * 0x1.0p-53 }
}

/// 日付の鍵（端末の暦で yyyy-MM-dd）
enum Days {
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func offset(_ date: Date, days: Int, calendar: Calendar = .current) -> String {
        key(calendar.date(byAdding: .day, value: days, to: date) ?? date, calendar: calendar)
    }

    static func seed(_ day: String) -> UInt64 {
        var h: UInt64 = 1_469_598_103_934_665_603
        for b in day.utf8 { h = (h ^ UInt64(b)) &* 1_099_511_628_211 }
        return h
    }
}

/// 渡りの道の 7 区間（北の湿地 → 南の湖）。空の色と地上の景色が変わる
enum Region: Int, CaseIterable, Sendable {
    case marsh, meadow, paddy, river, pass, coast, lake

    var name: String {
        switch self {
        case .marsh: tr("北の湿地", "Northern marsh")
        case .meadow: tr("朝の草原", "Morning meadow")
        case .paddy: tr("田んぼの里", "Rice-field village")
        case .river: tr("大きな川", "The wide river")
        case .pass: tr("山あいの峠", "Mountain pass")
        case .coast: tr("夕方の海岸", "Evening coast")
        case .lake: tr("南の湖", "Southern lake")
        }
    }

    var time: String {
        switch self {
        case .marsh: tr("夜明け", "Dawn")
        case .meadow: tr("朝", "Morning")
        case .paddy, .river: tr("昼", "Noon")
        case .pass: tr("午後", "Afternoon")
        case .coast: tr("夕方", "Evening")
        case .lake: tr("日暮れ", "Dusk")
        }
    }
}

/// 鳥の種類（群れの形と羽の色が違う）。最初の 4 種は毎日の旅とはじめての旅で出会う、残りは Pro の旅で
struct Species: Identifiable, Sendable, Hashable {
    let id: Int
    let nameJA: String
    let nameEN: String
    let noteJA: String
    let noteEN: String
    /// 群れの形（Sky.pattern）
    let pattern: Int
    /// 体・翼の先・腹（16 進の色）
    let body: UInt32
    let tip: UInt32
    let belly: UInt32
    /// 翼の長さ（絵の形）
    let span: Double

    var name: String { tr(nameJA, nameEN) }
    var note: String { tr(noteJA, noteEN) }

    static let all: [Species] = [
        Species(id: 0, nameJA: "マガン", nameEN: "Greater white-fronted goose", noteJA: "V 字で飛ぶ。先頭の 4 羽が風を切る", noteEN: "Flies in a V. The four in front cut the wind", pattern: 0, body: 0x5B5048, tip: 0x2F2925, belly: 0xEDE6DA, span: 1.0),
        Species(id: 1, nameJA: "ツバメ", nameEN: "Barn swallow", noteJA: "ばらけて飛ぶ。小さな群れが鷹に狙われやすい", noteEN: "Flies loose. Small bunches tempt the hawk", pattern: 1, body: 0x1F2D4D, tip: 0x121A2E, belly: 0xF4E9DC, span: 0.85),
        Species(id: 2, nameJA: "タンチョウ", nameEN: "Red-crowned crane", noteJA: "ななめの列で飛ぶ。4 段に広がる", noteEN: "Flies in a slanting line over four rows", pattern: 2, body: 0xF3F1EC, tip: 0x26262A, belly: 0xFFFFFF, span: 1.25),
        Species(id: 3, nameJA: "オナガガモ", nameEN: "Northern pintail", noteJA: "2 つのかたまりで飛ぶ。大きな群れは鷹も避ける", noteEN: "Flies in two big bunches the hawk won't touch", pattern: 3, body: 0x8A7B6C, tip: 0x3D352E, belly: 0xF2EEE6, span: 0.95),
        Species(id: 4, nameJA: "コハクチョウ", nameEN: "Tundra swan", noteJA: "白い V 字。日暮れの湖が似合う", noteEN: "A white V. Made for a dusk lake", pattern: 0, body: 0xF7F7F4, tip: 0xD9D6CF, belly: 0xFFFFFF, span: 1.3),
        Species(id: 5, nameJA: "コアジサシ", nameEN: "Little tern", noteJA: "海から来る小さな群れ。風に軽い", noteEN: "A small flock off the sea. Light on the wind", pattern: 1, body: 0xE9ECEF, tip: 0x2A2D33, belly: 0xFFFFFF, span: 0.9),
        Species(id: 6, nameJA: "ナベヅル", nameEN: "Hooded crane", noteJA: "灰色の長い列。峠をこえて南へ", noteEN: "A long gray line over the passes", pattern: 2, body: 0x5E6670, tip: 0x2B3036, belly: 0xF5F3EF, span: 1.2),
        Species(id: 7, nameJA: "コガモ", nameEN: "Eurasian teal", noteJA: "緑の羽の小さなカモ。かたまって飛ぶ", noteEN: "A tiny duck with green wings. Flies bunched", pattern: 3, body: 0x7D6F62, tip: 0x2E6B57, belly: 0xEFE8DD, span: 0.8),
        Species(id: 8, nameJA: "キョクアジサシ", nameEN: "Arctic tern", noteJA: "いちばん遠くまで渡る鳥", noteEN: "The bird that migrates the farthest", pattern: 1, body: 0xDCE1E6, tip: 0x1E2126, belly: 0xFFFFFF, span: 0.95),
        Species(id: 9, nameJA: "ハマシギ", nameEN: "Dunlin", noteJA: "干潟の群れ。いっせいに向きを変える", noteEN: "A mudflat flock that turns as one", pattern: 1, body: 0x8E7A66, tip: 0x3A3129, belly: 0xF1ECE4, span: 0.75),
        Species(id: 10, nameJA: "コウノトリ", nameEN: "Oriental stork", noteJA: "白と黒の大きな翼。上昇気流に乗る", noteEN: "Big black-and-white wings that ride thermals", pattern: 2, body: 0xF4F2EE, tip: 0x1B1C20, belly: 0xFFFFFF, span: 1.35),
        Species(id: 11, nameJA: "ヒシクイ", nameEN: "Bean goose", noteJA: "大きなガンの V 字。最後の旅の主役", noteEN: "A big goose V. Star of the last journey", pattern: 0, body: 0x4E443B, tip: 0x26201B, belly: 0xE6DDCF, span: 1.1),
    ]
}

/// 旅：7 区間。決まった旅（4 本。1 本目は無料）か、毎日の旅（日付で決まる。だれでも）
enum JourneyKind: Hashable, Codable, Sendable {
    case daily(String)
    case route(Int)
    case tutorial

    var key: String {
        switch self {
        case .daily(let d): "d-" + d
        case .route(let i): "r-\(i)"
        case .tutorial: "t"
        }
    }
}

struct Journey: Sendable {
    let kind: JourneyKind
    let species: Species
    let skies: [Sky]

    static let sections = 7
    static let flock = 12

    /// 決まった旅（群れの形ごとに 1 本）
    struct Route: Sendable {
        let id: Int
        let nameJA: String
        let nameEN: String
        let species: Int
        var name: String { tr(nameJA, nameEN) }
        var pro: Bool { id != 0 }
    }

    static let routes: [Route] = [
        Route(id: 0, nameJA: "はじめての渡り", nameEN: "First migration", species: 0),
        Route(id: 1, nameJA: "海をわたる", nameEN: "Over the sea", species: 5),
        Route(id: 2, nameJA: "峠をこえる", nameEN: "Through the passes", species: 6),
        Route(id: 3, nameJA: "島づたいに", nameEN: "Island hopping", species: 7),
    ]

    static func skies(pattern: Int, tier: Int) -> [Sky] {
        SkyData.all.filter { $0.pattern == pattern && $0.tier == tier }
    }

    static func route(_ i: Int) -> Journey {
        let r = routes[i]
        let sp = Species.all[r.species]
        return Journey(kind: .route(i), species: sp, skies: (0..<sections).map { skies(pattern: sp.pattern, tier: $0)[0] })
    }

    /// 毎日の旅：日付の種で鳥（最初の 4 種と Pro の 8 種のどれか）と 7 区間を選ぶ
    static func daily(_ day: String) -> Journey {
        var rng = SeededRandom(seed: Days.seed(day))
        let sp = Species.all[rng.int(Species.all.count)]
        let list = (0..<sections).map { t -> Sky in
            let pool = Array(skies(pattern: sp.pattern, tier: t).dropFirst())
            return pool[rng.int(pool.count)]
        }
        return Journey(kind: .daily(day), species: sp, skies: list)
    }

    /// はじめての 1 区間：2 つのかたまり。上の段の群れに「下へ」を 1 つ置くと、全員が休み場に着く
    static let tutorialSky = Sky(rows: [".........", "......C..", ".........", ".........", ".........", ".........", "........."],
                                 entry: 2, restTop: 2, restBot: 3, pattern: 3, tier: 0, limit: 2, strays: [], solution: [(12, 2)])

    static let tutorial = Journey(kind: .tutorial, species: Species.all[3], skies: [tutorialSky])

    static func of(_ kind: JourneyKind) -> Journey {
        switch kind {
        case .daily(let d): daily(d)
        case .route(let i): route(i)
        case .tutorial: tutorial
        }
    }
}

/// はぐれた鳥を、次の区間の迷い鳥のマスに分ける（1 つ目に多め）
enum Strays {
    static func place(lost: Int, in sky: Sky) -> [Int: Int] {
        guard lost > 0, !sky.strays.isEmpty else { return [:] }
        var out: [Int: Int] = [:]
        if sky.strays.count == 1 || lost == 1 {
            out[sky.strays[0]] = lost
        } else {
            out[sky.strays[0]] = (lost + 1) / 2
            out[sky.strays[1]] = lost / 2
        }
        return out
    }
}

/// 区間の星：はぐれなければ 3、2 羽まで 2、1 羽でも着けば 1
enum Stars {
    static func section(_ r: FlightResult) -> Int {
        if r.arrived == 0 { return 0 }
        if r.lost == 0 { return 3 }
        return r.lost <= 2 ? 2 : 1
    }

    /// 旅の星：12 羽そろって 3、9 羽以上 2、1 羽でも 1
    static func journey(birds: Int) -> Int {
        birds >= Journey.flock ? 3 : (birds >= 9 ? 2 : (birds > 0 ? 1 : 0))
    }
}

/// 旅の途中（1 区間ごとに保存）
struct JourneyRun: Codable, Equatable, Sendable {
    var section = 0
    var birds = Journey.flock
    /// 前の区間ではぐれた羽数（この区間の迷い鳥）
    var lostBefore = 0
    var stars: [Int] = []
    var rewindsUsed = 0
    var total = Journey.sections
    var done: Bool { section >= total || birds == 0 }

    static func fresh(_ kind: JourneyKind) -> JourneyRun {
        var r = JourneyRun()
        if kind == .tutorial { r.total = 1 }
        return r
    }
}

/// 終えた毎日の旅
struct DayRecord: Codable, Hashable, Sendable {
    var birds: Int
    var stars: Int
    var species: Int
}

/// 保存するもの（端末の中だけ。UserDefaults に JSON で。保存は 1 区間ごと）
struct SaveData: Codable, Equatable, Sendable {
    var tutorialDone = false
    var streak = 0
    var bestStreak = 0
    var lastDay: String?
    var days: [String: DayRecord] = [:]
    var runs: [String: JourneyRun] = [:]
    /// 決まった旅のいちばんよい羽数
    var routeBest: [Int: Int] = [:]
    var birdsHome = 0
    var flights = 0
    var rescued = 0
    /// 出会った鳥
    var seen: Set<Int> = []
    /// 羽の色（0 は自然の色。Pro で 4 色）
    var plumage = 0

    /// 区間を飛び終えた。旅が終わったら記録する
    mutating func finishSection(_ kind: JourneyKind, result r: FlightResult, species: Int, today: String, yesterday: String) {
        var run = runs[kind.key] ?? JourneyRun.fresh(kind)
        guard !run.done else { return }
        flights += 1
        rescued += r.picked
        seen.insert(species)
        run.stars.append(Stars.section(r))
        run.birds = r.arrived
        run.lostBefore = r.lost
        run.section += 1
        runs[kind.key] = run
        guard run.done else { return }
        birdsHome += run.birds
        switch kind {
        case .daily(let d):
            days[d] = DayRecord(birds: run.birds, stars: Stars.journey(birds: run.birds), species: species)
            if d == today && lastDay != today {
                streak = lastDay == yesterday ? streak + 1 : 1
                bestStreak = max(bestStreak, streak)
                lastDay = today
            }
        case .route(let i):
            routeBest[i] = max(routeBest[i] ?? 0, run.birds)
        case .tutorial:
            tutorialDone = true
        }
    }

    /// 起動したとき：昨日も今日も旅を終えていなければ、続けた日を 0 にする
    mutating func refreshStreak(today: String, yesterday: String) {
        if let last = lastDay, last != today, last != yesterday { streak = 0 }
    }

    static let key = "save.v1"

    static func load(_ defaults: UserDefaults = .standard) -> SaveData {
        guard let data = defaults.data(forKey: key), let s = try? JSONDecoder().decode(SaveData.self, from: data) else { return SaveData() }
        return s
    }

    func store(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}

/// 羽の色（Pro）
struct Plumage: Identifiable, Sendable {
    let id: Int
    let nameJA: String
    let nameEN: String
    /// 0 なら鳥の自然の色
    let tint: UInt32
    var name: String { tr(nameJA, nameEN) }

    static let all: [Plumage] = [
        Plumage(id: 0, nameJA: "自然の色", nameEN: "Natural", tint: 0),
        Plumage(id: 1, nameJA: "朝焼け", nameEN: "Sunrise", tint: 0xE58A5C),
        Plumage(id: 2, nameJA: "月夜", nameEN: "Moonlight", tint: 0x7C8FC9),
        Plumage(id: 3, nameJA: "若葉", nameEN: "New leaf", tint: 0x6FAE7C),
        Plumage(id: 4, nameJA: "金の羽", nameEN: "Golden", tint: 0xD9A73E),
    ]
}
