import Foundation
import Observation
import SwiftUI

enum Screen: Hashable { case home, play }

enum SheetKind: String, Identifiable {
    case result, journeys, birds, settings, paywall, howto
    var id: String { rawValue }
}

/// 区間の結果（結果のシート）
struct Summary {
    var kind: JourneyKind
    var region: Region
    var section: Int
    var result: FlightResult
    var stars: Int
    var waiting: Int
    var journeyDone: Bool
    var birds: Int
    var journeyStars: [Int]
    var streak: Int
    var canRewind: Bool
}

@MainActor
@Observable
final class AppModel {
    // MARK: 保存
    let persists: Bool
    var save: SaveData { didSet { if persists { save.store() } } }
    var onboarded: Bool { didSet { if persists { UserDefaults.standard.set(onboarded, forKey: "onboarded") } } }
    var soundOn: Bool { didSet { if persists { UserDefaults.standard.set(soundOn, forKey: "soundOn") } } }
    var hapticsOn: Bool { didSet { if persists { UserDefaults.standard.set(hapticsOn, forKey: "hapticsOn") } } }
    /// Pro：風の数も巻き戻しも気にしない「のんびり」
    var relaxed: Bool { didSet { if persists { UserDefaults.standard.set(relaxed, forKey: "relaxed") } } }

    // MARK: 画面
    var screen: Screen = .home
    var activeSheet: SheetKind?
    var onboardingPage = 0
    var now: Date
    let calendar = Calendar.current
    /// 撮影の静止画（動きを止める）
    var still = false
    var reduceMotion = false
    var uiTest = false

    // MARK: 課金
    let purchases: PurchaseStore
    var forcePro = false
    var isPro: Bool { forcePro || purchases.entitlements.isPro }
    static let bundleID = Bundle.main.bundleIdentifier ?? "com.enludus.daily.029"
    static let proID = ProductID.pro(bundleID: bundleID)

    // MARK: 旅
    var journey: Journey = .tutorial
    var run = JourneyRun.fresh(.tutorial)
    var winds: [Int: Wind] = [:]
    var flight: FlightResult?
    var tick = 0
    var flying = false
    var banner: String?
    var summary: Summary?
    /// 鷹がさらった・雷雲ではぐれたマス（光らせる）
    var flash: Int?
    @ObservationIgnored private var flyTask: Task<Void, Never>?
    @ObservationIgnored private var beforeFlight: SaveData?
    @ObservationIgnored private var windsBefore: [Int: Wind] = [:]

    // MARK: 手応え（数が変わると振動・音）
    var pressTick = 0
    var placeTick = 0
    var turnTick = 0
    var bumpTick = 0
    var launchTick = 0
    var cloudTick = 0
    var hawkTick = 0
    var pickTick = 0
    var arriveTick = 0
    var missTick = 0
    var perfectTick = 0
    var mergeTick = 0
    var journeyTick = 0

    init(persists: Bool = true, now: Date = Date()) {
        self.persists = persists
        self.now = now
        let d = UserDefaults.standard
        save = persists ? SaveData.load() : SaveData()
        onboarded = persists ? d.bool(forKey: "onboarded") : false
        soundOn = persists ? (d.object(forKey: "soundOn") as? Bool ?? true) : true
        hapticsOn = persists ? (d.object(forKey: "hapticsOn") as? Bool ?? true) : true
        relaxed = persists ? d.bool(forKey: "relaxed") : false
        purchases = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        if persists { save.refreshStreak(today: today, yesterday: yesterday) }
    }

    var today: String { Days.key(now, calendar: calendar) }
    var yesterday: String { Days.offset(now, days: -1, calendar: calendar) }
    var todayJourney: Journey { Journey.daily(today) }
    var todayRun: JourneyRun { save.runs[JourneyKind.daily(today).key] ?? JourneyRun() }
    var sky: Sky { journey.skies[min(run.section, journey.skies.count - 1)] }
    var region: Region { Region(rawValue: sky.tier) ?? .marsh }
    var unlimited: Bool { isPro && relaxed }
    var windsLeft: Int { unlimited ? 99 : max(0, sky.limit - winds.count) }
    /// 巻き戻しは 1 つの旅に 2 回（のんびりはいくらでも）
    static let rewindsPerJourney = 2
    var rewindsLeft: Int { unlimited ? 99 : max(0, Self.rewindsPerJourney - run.rewindsUsed) }
    /// この区間で待っている迷い鳥
    var strays: [Int: Int] { Strays.place(lost: run.lostBefore, in: sky) }
    var waiting: Int { strays.values.reduce(0, +) }
    var currentBirds: [BirdSpot] {
        if let flight, tick < flight.ticks.count { return flight.ticks[tick].birds }
        return []
    }

    // MARK: 始める

    func startToday() {
        pressTick += 1
        if !save.tutorialDone && save.runs.isEmpty {
            begin(.tutorial)
            return
        }
        if todayRun.done {
            activeSheet = .journeys
            return
        }
        begin(.daily(today))
    }

    func startRoute(_ i: Int) {
        guard i == 0 || isPro else { switchSheet(to: .paywall); return }
        activeSheet = nil
        begin(.route(i))
    }

    func startPast(_ day: String) {
        guard isPro else { switchSheet(to: .paywall); return }
        activeSheet = nil
        begin(.daily(day))
    }

    func begin(_ kind: JourneyKind) {
        flyTask?.cancel()
        journey = Journey.of(kind)
        var r = save.runs[kind.key] ?? JourneyRun.fresh(kind)
        if r.done {
            // 終えた旅はもう一度はじめから（毎日の旅の記録と続けた日は変わらない）
            r = JourneyRun.fresh(kind)
            if !still { save.runs[kind.key] = r }
        }
        run = r
        resetSection()
        screen = .play
    }

    private func resetSection() {
        winds = [:]
        flight = nil
        tick = 0
        flying = false
        flash = nil
        summary = nil
        banner = firstBanner
    }

    private var firstBanner: String? {
        if case .tutorial = journey.kind {
            return tr("上の段の群れは、このままだと休み場の上を通りすぎる。光るマスをタップして「下へ」の風を置こう",
                      "The top bunch will fly over the rest stop. Tap the glowing cell to place a Down wind")
        }
        if waiting > 0 {
            return trf("はぐれた %d 羽が空で待っています。群れを通らせて拾おう", "%d lost birds are waiting. Fly through them to pick them up", waiting)
        }
        if !sky.hawks.isEmpty && run.section <= 2 {
            return tr("鷹は、まわりに仲間がいない 3 羽以下の群れを狙う", "The hawk hunts bunches of 3 or fewer with no neighbors")
        }
        return nil
    }

    var title: String {
        switch journey.kind {
        case .daily(let d) where d == today: tr("今日の旅", "Today's journey")
        case .daily(let d): trf("%@ の旅", "Journey of %@", String(d.suffix(5)))
        case .route(let i): Journey.routes[i].name
        case .tutorial: tr("はじめての風", "Your first wind")
        }
    }

    // MARK: 風を置く

    /// マスをタップ：置く → 向きを回す（上 → 下 → 追い風）→ 外す
    func tap(cell: Int) {
        guard screen == .play, !flying, flight == nil else { return }
        guard sky.placeable(cell) else {
            bumpTick += 1
            Sound.play(.bump, on: soundOn)
            if sky.isHawk(cell) {
                banner = tr("鷹のいるマスには置けません", "You can't place wind on the hawk")
            } else if sky.isCloud(cell) {
                banner = tr("雷雲の中には置けません", "You can't place wind in a storm cloud")
            } else if sky.isMountain(cell) {
                banner = tr("山には置けません", "You can't place wind on a mountain")
            } else {
                banner = tr("上昇気流のマスは、いつも上へ運びます", "Thermals always lift birds up")
            }
            return
        }
        if let w = winds[cell] {
            if let n = w.next {
                winds[cell] = n
                turnTick += 1
                Sound.play(.turn, on: soundOn)
            } else {
                winds[cell] = nil
                pressTick += 1
                Sound.play(.remove, on: soundOn)
            }
        } else {
            guard windsLeft > 0 else {
                bumpTick += 1
                Sound.play(.bump, on: soundOn)
                banner = tr("置ける風はここまで。どれかをタップして回すか、外そう", "No winds left. Tap one to turn or remove it")
                return
            }
            winds[cell] = .up
            placeTick += 1
            Sound.play(.place, on: soundOn)
        }
        if case .tutorial = journey.kind {
            banner = winds[12] == .down
                ? tr("それで OK。下の「飛ばす」で群れを放そう", "That's it. Tap Fly below to release the flock")
                : tr("もう一度タップすると「下へ」に変わります", "Tap again to turn it into Down")
        } else {
            banner = nil
        }
    }

    func clearWinds() {
        guard !flying, flight == nil, !winds.isEmpty else { return }
        pressTick += 1
        winds = [:]
        Sound.play(.remove, on: soundOn)
    }

    // MARK: 飛ばす

    static let tickSeconds = 0.32

    func fly() {
        guard !flying, flight == nil, run.birds > 0 else { return }
        pressTick += 1
        launchTick += 1
        Sound.play(.launch, on: soundOn)
        banner = nil
        let result = Flight.run(sky, winds: winds, birds: run.birds, strays: strays)
        flight = result
        tick = 0
        flying = true
        windsBefore = winds
        if still || uiTest || reduceMotion {
            for i in result.ticks.indices { react(result.ticks[i].events, quiet: true) }
            tick = result.ticks.count - 1
            flying = false
            if !still { land(result) }
            return
        }
        flyTask = Task { [weak self] in
            for i in 1..<result.ticks.count {
                try? await Task.sleep(for: .milliseconds(Int(Self.tickSeconds * 1000)))
                guard let self, !Task.isCancelled else { return }
                withAnimation(.linear(duration: Self.tickSeconds)) { self.tick = i }
                self.react(result.ticks[i].events, quiet: false)
            }
            try? await Task.sleep(for: .milliseconds(450))
            guard let self, !Task.isCancelled else { return }
            self.flying = false
            self.land(result)
        }
    }

    /// 1 刻みのできごと：音と振動
    private func react(_ events: [FlightEvent], quiet: Bool) {
        for e in events {
            switch e {
            case .cloud(let c, _):
                flash = c
                if !quiet { cloudTick += 1; Sound.play(.thunder, on: soundOn) }
            case .hawk(_, _, let c):
                flash = c
                if !quiet { hawkTick += 1; Sound.play(.hawk, on: soundOn) }
            case .picked:
                if !quiet { pickTick += 1; Sound.play(.pick, on: soundOn) }
            case .arrived:
                if !quiet { arriveTick += 1; Sound.play(.arrive, on: soundOn) }
            case .missed:
                if !quiet { missTick += 1; Sound.play(.miss, on: soundOn) }
            case .bump:
                if !quiet { bumpTick += 1 }
            case .merged:
                if !quiet { mergeTick += 1; Sound.play(.merge, on: soundOn) }
            }
        }
    }

    /// 飛び終えた：記録して結果を出す
    func land(_ result: FlightResult) {
        beforeFlight = save
        var s = save
        s.finishSection(journey.kind, result: result, species: journey.species.id, today: today, yesterday: yesterday)
        let newRun = s.runs[journey.kind.key] ?? run
        save = s
        let stars = Stars.section(result)
        if stars == 3 {
            perfectTick += 1
        }
        if newRun.done {
            journeyTick += 1
            Sound.play(.journey, on: soundOn)
        } else if stars == 3 {
            Sound.play(.perfect, on: soundOn)
        }
        summary = Summary(kind: journey.kind, region: region, section: run.section, result: result, stars: stars, waiting: waiting,
                          journeyDone: newRun.done, birds: newRun.birds, journeyStars: newRun.stars, streak: s.streak,
                          canRewind: result.lost > 0 && rewindsLeft > 0 && journey.kind != .tutorial)
        run = newRun
        activeSheet = .result
    }

    /// 巻き戻す：飛ぶ前に戻して、同じ風から置き直す（1 つの旅に 2 回）
    func rewind() {
        guard let before = beforeFlight, let summary, summary.canRewind else { return }
        pressTick += 1
        var s = before
        var r = s.runs[journey.kind.key] ?? JourneyRun.fresh(journey.kind)
        r.rewindsUsed += 1
        s.runs[journey.kind.key] = r
        save = s
        run = r
        activeSheet = nil
        self.summary = nil
        let keep = windsBefore
        resetSection()
        winds = keep
        banner = trf("巻き戻しました。風を置き直そう（この旅であと %d 回）", "Rewound. Rearrange the winds (%d left this journey)", rewindsLeft)
        Sound.play(.remove, on: soundOn)
    }

    /// 結果のあと：次の区間へ（旅が終わっていればホームへ）
    func next() {
        guard let summary else { activeSheet = nil; return }
        activeSheet = nil
        self.summary = nil
        // シートが閉じきってから次の区間を出す
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard let self else { return }
            if summary.journeyDone {
                if summary.kind == .tutorial {
                    self.begin(.daily(self.today))
                } else {
                    self.screen = .home
                }
            } else {
                self.resetSection()
            }
        }
    }

    func resultClosed() {
        guard let summary else { return }
        self.summary = nil
        if summary.journeyDone { screen = .home } else { resetSection() }
    }

    func quit() {
        flyTask?.cancel()
        pressTick += 1
        if flying, let f = flight {
            // 飛んでいる途中で戻ったら、その飛び方で記録する
            flying = false
            land(f)
            activeSheet = nil
            summary = nil
        }
        screen = .home
        banner = nil
    }

    func refreshDay() {
        now = Date()
        save.refreshStreak(today: today, yesterday: yesterday)
    }

    func syncPro() {
        if !isPro, case .route(let i) = journey.kind, i != 0, screen == .play { screen = .home }
    }

    /// シートから別のシートへ（閉じきってから開く。2 枚のシートが同時に残らないように）
    func switchSheet(to sheet: SheetKind) {
        pressTick += 1
        activeSheet = nil
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            self?.activeSheet = sheet
        }
    }

    func finishOnboarding() {
        pressTick += 1
        onboarded = true
    }

    func setPlumage(_ id: Int) {
        guard id == 0 || isPro else { switchSheet(to: .paywall); return }
        pressTick += 1
        save.plumage = id
    }

    /// 過去 30 日（今日を除く）
    var pastDays: [String] {
        (1...30).map { Days.offset(now, days: -$0, calendar: calendar) }
    }
}
