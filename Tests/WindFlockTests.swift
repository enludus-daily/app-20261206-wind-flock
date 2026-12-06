import Foundation
import Testing
@testable import WindFlock

private func sky(_ rows: [String], entry: Int = 3, rest: ClosedRange<Int> = 0...6, pattern: Int = 3) -> Sky {
    Sky(rows: rows, entry: entry, restTop: rest.lowerBound, restBot: rest.upperBound, pattern: pattern, tier: 0, limit: 5, strays: [], solution: [])
}

private let empty = Array(repeating: ".........", count: 7)

private func isArrival(_ e: FlightEvent) -> Bool {
    if case .arrived = e { return true }
    return false
}

struct FlightRuleTests {
    @Test func birdsFlyStraightWithoutWind() {
        // 2 つのかたまり（入る段 3 → 2 段目と 4 段目）。休み場が 2 段目だけなら、2 段目の 8 羽だけ着く
        let r = Flight.run(sky(empty, rest: 2...2), winds: [:], birds: 12)
        #expect(r.arrived == 8)
        #expect(r.missed == 4)
    }

    @Test func downWindShiftsOneRow() {
        // 2 段目の (3, 2) に下の風：2 段目の群れは 3 段目へ。4 段目の群れはそのまま
        let r = Flight.run(sky(empty, rest: 3...3), winds: [2 * 9 + 3: .down], birds: 12)
        #expect(r.arrived == 8)
        let up = Flight.run(sky(empty, rest: 3...3), winds: [4 * 9 + 3: .up], birds: 12)
        #expect(up.arrived == 4)
    }

    @Test func tailwindCarriesTwoCells() {
        let a = Flight.run(sky(empty, rest: 0...6), winds: [:], birds: 12)
        let b = Flight.run(sky(empty, rest: 0...6), winds: [2 * 9 + 0: .tail], birds: 12)
        #expect(a.arrived == 12 && b.arrived == 12)
        #expect(b.ticks.count < a.ticks.count || b.ticks.count == a.ticks.count)
        // 追い風を通った群れは、通らない群れより 1 刻み早く右の端に着く
        let lead = b.ticks.firstIndex { $0.events.contains(where: isArrival) }
        let leadA = a.ticks.firstIndex { $0.events.contains(where: isArrival) }
        #expect((lead ?? 99) < (leadA ?? 0))
    }

    @Test func stormCloudLosesOneBirdPerBunch() {
        var rows = empty
        rows[2] = "....C...."
        let r = Flight.run(sky(rows), winds: [:], birds: 12)
        // 2 段目には 2 つの群れが通る → 2 羽はぐれる
        #expect(r.cloud == 2)
        #expect(r.arrived == 10)
    }

    @Test func mountainLiftsTheBunch() {
        var rows = empty
        rows[4] = ".....M..."
        rows[5] = ".....M..."
        rows[6] = ".....M..."
        let r = Flight.run(sky(rows, rest: 2...3), winds: [:], birds: 12)
        // 4 段目の群れは山の前で 3 段目へ上がる
        #expect(r.bumps >= 1)
        #expect(r.arrived == 12)
    }

    @Test func thermalLiftsWithoutAWind() {
        var rows = empty
        rows[4] = "...U....."
        let r = Flight.run(sky(rows, rest: 2...3), winds: [:], birds: 12)
        #expect(r.arrived == 12)
    }

    @Test func hawkTakesFromALoneSmallBunchOnly() {
        var rows = empty
        rows[3] = "....H...."
        // かたまり 4 羽ずつ：大きいので狙われない
        let big = Flight.run(sky(rows), winds: [:], birds: 12)
        #expect(big.hawk == 0)
        // 羽数が減って 3 羽以下のかたまりができると、ひとりの群れは狙われる
        let small = Flight.run(sky(rows), winds: [:], birds: 7)
        #expect(small.hawk == 1)
    }

    @Test func strayIsPickedUpOnThePath() {
        let r = Flight.run(sky(empty), winds: [:], birds: 12, strays: [2 * 9 + 5: 3])
        #expect(r.picked == 3)
        #expect(r.arrived == 15)
    }

    @Test func bunchesInTheSameCellMerge() {
        // 先頭の群れを下へ、4 段目の群れを追い風で追いつかせて上へ：3 段目でまとまる
        let r = Flight.run(sky(empty, rest: 3...3), winds: [2 * 9 + 2: .down, 4 * 9 + 0: .tail, 4 * 9 + 2: .up], birds: 12)
        #expect(r.arrived == 12)
        let last = r.ticks[r.ticks.count / 2].birds
        #expect(last.contains { $0.size > 4 })
    }

    @Test func formationLosesBirdsFromTheBack() {
        let g = Formation.groups(pattern: 0, entry: 3, birds: 9)
        #expect(g.reduce(0) { $0 + $1.n } == 9)
        #expect(g[0].n == 4)
    }
}

struct SkyDataTests {
    @Test func everySkyIsClearedByItsSolutionWithAllTwelve() {
        #expect(SkyData.all.count == 168)
        for (i, s) in SkyData.all.enumerated() {
            let r = Flight.run(s, winds: s.solutionWinds, birds: 12)
            #expect(r.arrived == 12, "sky \(i)")
            #expect(s.solution.count <= s.limit, "sky \(i)")
            #expect(s.solution.allSatisfy { s.placeable($0.0) }, "sky \(i)")
            // 迷い鳥がいても、解き方で全員着く（迷い鳥のマスに 1 羽ずつ。scripts/sky と同じ確かめ方）
            let st = Dictionary(uniqueKeysWithValues: s.strays.map { ($0, 1) })
            #expect(Flight.run(s, winds: s.solutionWinds, birds: 12, strays: st).arrived >= 12, "sky \(i)")
        }
    }

    @Test func withoutWindsAtMostThirtyPercentArrive() {
        for (i, s) in SkyData.all.enumerated() {
            #expect(Flight.run(s, winds: [:], birds: 12).arrived * 10 <= 12 * 3, "sky \(i)")
        }
        #expect(Flight.run(Journey.tutorialSky, winds: [:], birds: 12).arrived <= 4)
        #expect(Flight.run(Journey.tutorialSky, winds: [12: .down], birds: 12).arrived == 12)
    }

    /// 惜しい：はぐれた鳥の 5〜7 割は、解き方の道の上（拾える位置）に出る
    @Test func strayCellsAreReachableHalfToSeventyPercent() {
        var on = 0, all = 0
        for s in SkyData.all {
            let r = Flight.run(s, winds: s.solutionWinds, birds: 12)
            for c in s.strays {
                all += 1
                if r.visited.contains(c) { on += 1 }
            }
        }
        let rate = Double(on) / Double(all)
        #expect(rate >= 0.5 && rate <= 0.7, "rate \(rate)")
    }

    /// 怖い：でたらめに風を置くと、鷹のいる区間の 3〜5 割で 1 羽以上さらわれる
    @Test func randomWindsGetCaughtByTheHawkThirtyToFiftyPercent() {
        var rng = SeededRandom(seed: 2026)
        var hit = 0, trials = 0
        for s in SkyData.all where !s.hawks.isEmpty {
            for _ in 0..<40 {
                var w: [Int: Wind] = [:]
                for _ in 0..<s.limit {
                    let v = Flight.run(s, winds: w, birds: 12).visited.filter { w[$0] == nil && s.placeable($0) }.sorted()
                    guard !v.isEmpty else { break }
                    w[v[rng.int(v.count)]] = Wind(rawValue: 1 + rng.int(3))
                }
                trials += 1
                if Flight.run(s, winds: w, birds: 12).hawk > 0 { hit += 1 }
            }
        }
        let rate = Double(hit) / Double(trials)
        #expect(rate >= 0.3 && rate <= 0.5, "rate \(rate)")
    }
}

struct JourneyTests {
    @Test func dailyJourneyIsFixedByTheDate() {
        let a = Journey.daily("2026-12-06"), b = Journey.daily("2026-12-06")
        #expect(a.species.id == b.species.id)
        #expect(a.skies.map(\.rows) == b.skies.map(\.rows))
        #expect(a.skies.map(\.tier) == Array(0..<7))
        #expect(a.skies.allSatisfy { $0.pattern == a.species.pattern })
        let species = Set((1...40).map { Journey.daily(String(format: "2027-01-%02d", ($0 % 28) + 1)).species.id })
        #expect(species.count >= 6)
    }

    @Test func routesUseTheirFirstSkies() {
        for i in 0..<4 {
            let j = Journey.route(i)
            #expect(j.skies.count == 7)
            #expect(j.skies.allSatisfy { $0.pattern == j.species.pattern })
        }
    }

    @Test func straysSplitAcrossTwoCells() {
        let s = SkyData.all[20]
        #expect(Strays.place(lost: 0, in: s).isEmpty)
        #expect(Strays.place(lost: 1, in: s).values.reduce(0, +) == 1)
        let three = Strays.place(lost: 3, in: s)
        #expect(three.values.reduce(0, +) == 3)
        #expect(three[s.strays[0]] == 2)
    }

    @Test func journeyCarriesBirdsAndCountsTheStreak() {
        var save = SaveData()
        let j = Journey.daily("2026-12-06")
        var lost = 0
        for (k, s) in j.skies.enumerated() {
            let birds = save.runs[JourneyKind.daily("2026-12-06").key]?.birds ?? 12
            var winds = s.solutionWinds
            if k == 2, let first = winds.keys.sorted().first { winds[first] = nil }
            let r = Flight.run(s, winds: winds, birds: birds, strays: Strays.place(lost: lost, in: s))
            lost = r.lost
            save.finishSection(.daily("2026-12-06"), result: r, species: j.species.id, today: "2026-12-06", yesterday: "2026-12-05")
            #expect(save.runs[JourneyKind.daily("2026-12-06").key]?.birds == r.arrived)
        }
        let run = save.runs[JourneyKind.daily("2026-12-06").key]
        #expect(run?.done == true)
        #expect(save.days["2026-12-06"]?.birds == run?.birds)
        #expect(save.streak == 1)
        #expect(save.seen.contains(j.species.id))
        // 次の日も終えると 2 日つづけて
        let j2 = Journey.daily("2026-12-07")
        for s in j2.skies {
            let birds = save.runs[JourneyKind.daily("2026-12-07").key]?.birds ?? 12
            save.finishSection(.daily("2026-12-07"), result: Flight.run(s, winds: s.solutionWinds, birds: birds), species: j2.species.id, today: "2026-12-07", yesterday: "2026-12-06")
        }
        #expect(save.streak == 2)
        save.refreshStreak(today: "2026-12-10", yesterday: "2026-12-09")
        #expect(save.streak == 0)
        #expect(save.bestStreak == 2)
    }

    @Test func tutorialIsOneSky() {
        var save = SaveData()
        let r = Flight.run(Journey.tutorialSky, winds: [12: .down], birds: 12)
        save.finishSection(.tutorial, result: r, species: 3, today: "2026-12-06", yesterday: "2026-12-05")
        #expect(save.tutorialDone)
        #expect(save.streak == 0)
    }

    @Test func sectionStars() {
        var r = FlightResult()
        r.arrived = 12
        #expect(Stars.section(r) == 3)
        r.cloud = 2
        #expect(Stars.section(r) == 2)
        r.hawk = 1
        #expect(Stars.section(r) == 1)
        #expect(Stars.journey(birds: 12) == 3)
        #expect(Stars.journey(birds: 9) == 2)
        #expect(Stars.journey(birds: 0) == 0)
    }

    @Test func saveRoundTrips() {
        var save = SaveData()
        save.seen = [1, 3]
        save.days["2026-12-06"] = DayRecord(birds: 11, stars: 2, species: 3)
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        save.store(defaults)
        #expect(SaveData.load(defaults) == save)
    }
}

@MainActor
struct AppModelTests {
    @Test func tapCyclesTheWindAndRespectsTheLimit() {
        let m = AppModel(persists: false, now: Date())
        m.begin(.tutorial)
        m.tap(cell: 12)
        #expect(m.winds[12] == .up)
        m.tap(cell: 12)
        #expect(m.winds[12] == .down)
        m.tap(cell: 12)
        #expect(m.winds[12] == .tail)
        m.tap(cell: 12)
        #expect(m.winds[12] == nil)
        m.tap(cell: 1)
        m.tap(cell: 2)
        m.tap(cell: 3)
        #expect(m.winds.count == 2)
        // 雷雲には置けない
        m.tap(cell: 15)
        #expect(m.winds[15] == nil)
    }

    @Test func rewindRestoresTheSection() {
        let m = AppModel(persists: false, now: Date())
        m.uiTest = true
        m.begin(.daily(m.today))
        m.fly()
        #expect(m.summary != nil)
        #expect(m.run.section == 1)
        if m.summary?.canRewind == true {
            m.rewind()
            #expect(m.run.section == 0)
            #expect(m.run.rewindsUsed == 1)
        }
    }
}
