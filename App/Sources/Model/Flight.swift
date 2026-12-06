import Foundation

/// 風（タップで置く。上 → 下 → 追い風 → 外す、の順に回る）
enum Wind: Int, Codable, CaseIterable, Sendable {
    case up = 1, down = 2, tail = 3

    var next: Wind? {
        switch self {
        case .up: .down
        case .down: .tail
        case .tail: nil
        }
    }

    var name: String {
        switch self {
        case .up: tr("上へ", "Up")
        case .down: tr("下へ", "Down")
        case .tail: tr("追い風", "Tailwind")
        }
    }
}

/// 空の 1 区間（横 9 × 縦 7 のマス）。地形：. 空、C 雷雲、M 山、U 上昇気流、H 鷹
struct Sky: Sendable {
    static let width = 9
    static let height = 7

    let rows: [String]
    let entry: Int
    let restTop: Int
    let restBot: Int
    /// 群れの形（0 V 字、1 ばらけた群れ、2 ななめの列、3 2 つのかたまり）
    let pattern: Int
    /// 旅の何区間目か（0 北の湿地 … 6 南の湖）
    let tier: Int
    /// 置ける風の数
    let limit: Int
    /// はぐれた鳥が次の区間で待つマス
    let strays: [Int]
    /// 解き手が見つけた置き方（マス, 風）
    let solution: [(Int, Int)]
    private let grid: [UInt8]

    init(rows: [String], entry: Int, restTop: Int, restBot: Int, pattern: Int, tier: Int, limit: Int, strays: [Int], solution: [(Int, Int)]) {
        self.rows = rows
        self.entry = entry
        self.restTop = restTop
        self.restBot = restBot
        self.pattern = pattern
        self.tier = tier
        self.limit = limit
        self.strays = strays
        self.solution = solution
        grid = rows.flatMap { Array($0.utf8) }
    }

    func at(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, x < Self.width, y >= 0, y < Self.height else { return UInt8(ascii: ".") }
        return grid[y * Self.width + x]
    }

    func blocked(_ x: Int, _ y: Int) -> Bool { at(x, y) == UInt8(ascii: "M") }
    func isCloud(_ c: Int) -> Bool { grid[c] == UInt8(ascii: "C") }
    func isMountain(_ c: Int) -> Bool { grid[c] == UInt8(ascii: "M") }
    func isUpdraft(_ c: Int) -> Bool { grid[c] == UInt8(ascii: "U") }
    func isHawk(_ c: Int) -> Bool { grid[c] == UInt8(ascii: "H") }
    /// 風を置けるマス（何もない空）
    func placeable(_ c: Int) -> Bool { c >= 0 && c < grid.count && grid[c] == UInt8(ascii: ".") }
    var hawks: [Int] { grid.indices.filter { grid[$0] == UInt8(ascii: "H") } }
    var cells: Int { grid.count }
    var restRows: ClosedRange<Int> { restTop...restBot }

    var solutionWinds: [Int: Wind] {
        Dictionary(uniqueKeysWithValues: solution.compactMap { c, k in Wind(rawValue: k).map { (c, $0) } })
    }
}

/// 入ってくる群れ（x は盤の左の外）。羽数が減っていたら、うしろの群れから減らす。scripts/sky/sim.go と同じ
enum Formation {
    struct Start { var x: Int; var y: Int; var n: Int }

    static func groups(pattern: Int, entry e: Int, birds: Int) -> [Start] {
        var g: [Start]
        switch pattern {
        case 0: g = [Start(x: -1, y: e, n: 4), Start(x: -2, y: e - 1, n: 2), Start(x: -2, y: e + 1, n: 2), Start(x: -3, y: e - 2, n: 2), Start(x: -3, y: e + 2, n: 2)]
        case 1: g = [Start(x: -1, y: e - 2, n: 2), Start(x: -1, y: e, n: 3), Start(x: -1, y: e + 2, n: 2), Start(x: -2, y: e - 1, n: 2), Start(x: -2, y: e + 1, n: 3)]
        case 2: g = [Start(x: -1, y: e - 1, n: 3), Start(x: -2, y: e, n: 3), Start(x: -3, y: e + 1, n: 3), Start(x: -4, y: e + 2, n: 3)]
        default: g = [Start(x: -1, y: e - 1, n: 4), Start(x: -2, y: e + 1, n: 4), Start(x: -3, y: e - 1, n: 4)]
        }
        var total = g.reduce(0) { $0 + $1.n }
        var i = g.count - 1
        while total > birds && i >= 0 {
            while g[i].n > 0 && total > birds {
                g[i].n -= 1
                total -= 1
            }
            i -= 1
        }
        return g.filter { $0.n > 0 }
    }
}

/// 1 刻みの鳥の位置（画面はこの間をなめらかにつなぐ）
struct BirdSpot: Hashable, Sendable, Identifiable {
    var id: Int
    var x: Int
    var y: Int
    /// 群れの中の何羽目か・群れの羽数（マスの中の並べ方）
    var slot: Int
    var size: Int
    /// 右の端を越えた（着いた・はぐれた）
    var gone: Bool = false
}

enum FlightEvent: Hashable, Sendable {
    case cloud(cell: Int, bird: Int)
    case hawk(hawk: Int, bird: Int, cell: Int)
    case picked(cell: Int, count: Int)
    case arrived(count: Int)
    case missed(row: Int, count: Int)
    case bump(cell: Int)
    /// 2 つの群れが同じマスでまとまった
    case merged(cell: Int, size: Int)
}

struct FlightTick: Sendable {
    var birds: [BirdSpot]
    var events: [FlightEvent]
}

struct FlightResult: Sendable {
    var ticks: [FlightTick] = []
    var start = 0
    var arrived = 0
    var cloud = 0
    var hawk = 0
    var missed = 0
    var picked = 0
    var bumps = 0
    var lost: Int { cloud + hawk + missed }
    var visited: Set<Int> = []
}

/// 飛ぶ決まり（scripts/sky/sim.go と同じ。決まりのテストで、Go の解き手が見つけた置き方で全員が着くことを確かめる）。
/// 群れは毎刻、右へ 1 マス進む。いるマスの風：上 → 右上へ、下 → 右下へ、追い風 → 右へ 2 マス。上昇気流は上と同じ。
/// 山に入ろうとすると、その列で 1 段上がる。雷雲に入ると 1 羽はぐれる。迷い鳥のマスに入ると拾う。
/// 右の端を越えたとき、休み場の段なら着く。同じマスの群れはまとまる。
/// 鷹は、まわり 1 マスにいて、まわりに仲間の群れがいない 3 羽以下の群れから 1 羽さらう（1 区間に 1 回）
enum Flight {
    static let maxTicks = 40

    private struct Group {
        var x: Int
        var y: Int
        var ids: [Int]
        var n: Int { ids.count }
    }

    static func run(_ sky: Sky, winds: [Int: Wind], birds: Int, strays: [Int: Int] = [:]) -> FlightResult {
        let W = Sky.width, H = Sky.height
        var nextID = 0
        var groups: [Group] = Formation.groups(pattern: sky.pattern, entry: sky.entry, birds: birds).map { s in
            defer { nextID += s.n }
            return Group(x: s.x, y: s.y, ids: Array(nextID..<(nextID + s.n)))
        }
        var r = FlightResult()
        r.start = birds
        var st = strays
        let hawks = sky.hawks
        var hawkAlive = Array(repeating: true, count: hawks.count)
        var strayID = 100

        func spots(_ gs: [Group]) -> [BirdSpot] {
            gs.flatMap { g in g.ids.enumerated().map { BirdSpot(id: $1, x: g.x, y: g.y, slot: $0, size: g.n) } }
        }
        r.ticks.append(FlightTick(birds: spots(groups), events: []))

        var t = 0
        while t < maxTicks && !groups.isEmpty {
            t += 1
            var events: [FlightEvent] = []
            var next: [Group] = []
            var leaving: [BirdSpot] = []
            for g in groups {
                var eff: Wind?
                if g.x >= 0 && g.x < W {
                    let c = g.y * W + g.x
                    if let w = winds[c] { eff = w } else if sky.isUpdraft(c) { eff = .up }
                }
                var tx = g.x + 1, ty = g.y
                switch eff {
                case .up: ty = g.y - 1
                case .down: ty = g.y + 1
                case .tail:
                    if !sky.blocked(g.x + 1, g.y) && !sky.blocked(g.x + 2, g.y) { tx = g.x + 2 }
                case nil: break
                }
                ty = min(max(ty, 0), H - 1)
                if sky.blocked(tx, ty) {
                    r.bumps += 1
                    events.append(.bump(cell: ty * W + tx))
                    tx = g.x
                    ty = (g.y > 0 && !sky.blocked(g.x, g.y - 1)) ? g.y - 1 : g.y
                }
                var ids = g.ids
                if tx >= 0 && tx < W {
                    let c = ty * W + tx
                    if sky.isCloud(c), let lost = ids.popLast() {
                        r.cloud += 1
                        events.append(.cloud(cell: c, bird: lost))
                    }
                    if let v = st[c], v > 0 {
                        ids += (strayID..<(strayID + v))
                        strayID += v
                        r.picked += v
                        st[c] = nil
                        events.append(.picked(cell: c, count: v))
                    }
                    r.visited.insert(c)
                }
                if ids.isEmpty { continue }
                if tx >= W {
                    if sky.restRows.contains(ty) {
                        r.arrived += ids.count
                        events.append(.arrived(count: ids.count))
                    } else {
                        r.missed += ids.count
                        events.append(.missed(row: ty, count: ids.count))
                    }
                    leaving += ids.enumerated().map { BirdSpot(id: $1, x: tx, y: ty, slot: $0, size: ids.count, gone: true) }
                    continue
                }
                if let k = next.firstIndex(where: { $0.x == tx && $0.y == ty }) {
                    next[k].ids += ids
                    events.append(.merged(cell: ty * W + tx, size: next[k].ids.count))
                } else {
                    next.append(Group(x: tx, y: ty, ids: ids))
                }
            }
            groups = next
            for (hi, h) in hawks.enumerated() where hawkAlive[hi] {
                let hx = h % W, hy = h / W
                var best: Int?
                for (i, g) in groups.enumerated() {
                    guard g.x >= 0, abs(g.x - hx) <= 1, abs(g.y - hy) <= 1, g.n <= 3 else { continue }
                    let alone = !groups.indices.contains { j in j != i && abs(groups[j].x - g.x) <= 1 && abs(groups[j].y - g.y) <= 1 }
                    guard alone else { continue }
                    if let b = best {
                        let o = groups[b]
                        if g.n < o.n || (g.n == o.n && (g.y < o.y || (g.y == o.y && g.x < o.x))) { best = i }
                    } else {
                        best = i
                    }
                }
                if let b = best, let lost = groups[b].ids.popLast() {
                    r.hawk += 1
                    hawkAlive[hi] = false
                    events.append(.hawk(hawk: h, bird: lost, cell: groups[b].y * W + groups[b].x))
                }
            }
            groups.removeAll { $0.ids.isEmpty }
            r.ticks.append(FlightTick(birds: spots(groups) + leaving, events: events))
        }
        for g in groups { r.missed += g.n }
        return r
    }
}
