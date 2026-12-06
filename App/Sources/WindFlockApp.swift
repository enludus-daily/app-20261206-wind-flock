import SwiftUI
import UIKit

@main
struct WindFlockApp: App {
    private let model = Launch.shared

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        ZStack {
            if !model.onboarded {
                OnboardingView().transition(.opacity)
            } else if model.screen == .play {
                PlayView().transition(.opacity)
            } else {
                HomeView().transition(.opacity)
            }
        }
        // シートが出ている間は、下の画面を読み上げ・UI テストの対象から外す
        .accessibilityHidden(model.activeSheet != nil)
        .animation(Launch.isFreshUITest ? nil : .easeOut(duration: 0.25), value: model.screen)
        .transaction { t in
            if Launch.isFreshUITest {
                t.disablesAnimations = true
                t.animation = nil
            }
        }
        .environment(model)
        // 空を自前で描くので、ライトに固定する
        .preferredColorScheme(.light)
        .sheet(item: $model.activeSheet, onDismiss: {
            if model.summary != nil && model.activeSheet == nil { model.resultClosed() }
        }) { sheet in
            SheetContent(sheet: sheet)
                .environment(model)
                .environment(\.locale, Lang.locale)
                .presentationCornerRadius(Theme.radiusL)
                .presentationDetents([.large])
                .preferredColorScheme(.light)
        }
        // 手応えの表（README）：置く・回す・ぶつかる・放す・雷雲・鷹・拾う・まとまる・着く・はぐれる・全員・旅の終わり
        .sensoryFeedback(trigger: model.pressTick) { _, _ in model.hapticsOn ? .selection : nil }
        .sensoryFeedback(trigger: model.placeTick) { _, _ in model.hapticsOn ? .impact(flexibility: .soft, intensity: 0.6) : nil }
        .sensoryFeedback(trigger: model.turnTick) { _, _ in model.hapticsOn ? .impact(flexibility: .soft, intensity: 0.4) : nil }
        .sensoryFeedback(trigger: model.bumpTick) { _, _ in model.hapticsOn ? .impact(flexibility: .rigid, intensity: 0.35) : nil }
        .sensoryFeedback(trigger: model.launchTick) { _, _ in model.hapticsOn ? .impact(weight: .medium, intensity: 0.7) : nil }
        .sensoryFeedback(trigger: model.cloudTick) { _, _ in model.hapticsOn ? .impact(weight: .heavy, intensity: 0.9) : nil }
        .sensoryFeedback(trigger: model.hawkTick) { _, _ in model.hapticsOn ? .error : nil }
        .sensoryFeedback(trigger: model.pickTick) { _, _ in model.hapticsOn ? .impact(weight: .light, intensity: 0.7) : nil }
        .sensoryFeedback(trigger: model.arriveTick) { _, _ in model.hapticsOn ? .impact(flexibility: .soft, intensity: 0.5) : nil }
        .sensoryFeedback(trigger: model.missTick) { _, _ in model.hapticsOn ? .warning : nil }
        .sensoryFeedback(trigger: model.mergeTick) { _, _ in model.hapticsOn ? .impact(weight: .light, intensity: 0.5) : nil }
        .sensoryFeedback(trigger: model.perfectTick) { _, _ in model.hapticsOn ? .success : nil }
        .sensoryFeedback(trigger: model.journeyTick) { _, _ in model.hapticsOn ? .impact(weight: .heavy, intensity: 1) : nil }
        .modifier(WideOverride(on: Launch.scene == "wide" || Launch.scene == "widehome"))
        .background(Theme.sky(2).1.ignoresSafeArea())
        .task { await Launch.run(model) }
        .task {
            await model.purchases.load()
            model.syncPro()
        }
        .onAppear { model.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, v in model.reduceMotion = v }
        .onChange(of: scenePhase) { _, phase in
            guard !model.still, !Launch.isDemo, !Launch.isFreshUITest, phase == .active else { return }
            model.refreshDay()
        }
        .environment(\.locale, Lang.locale)
    }
}

/// 撮影の場面 wide だけ、広い画面の並べ方（size class regular）を強制する（Duo の内側は CI で描かれないため）
struct WideOverride: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on {
            GeometryReader { geo in
                let target: CGFloat = 820
                let scale = geo.size.width / target
                content
                    .environment(\.horizontalSizeClass, .regular)
                    .frame(width: target, height: geo.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
            }
            .background(Theme.sky(2).1.ignoresSafeArea())
        } else {
            content
        }
    }
}

/// 起動の仕方：ふつう・撮影（-screenshotScene <名前>）・デモ（-demo）・UI テスト（-uiTestFresh）。
/// 撮影とデモは見本のデータで動かし、保存されたデータを書き換えない
@MainActor
enum Launch {
    /// 撮る画面の名前。後ろに _ja を付けると日本語で撮る（CI のシミュレータは英語のため）
    static var scene: String? {
        var value = UserDefaults.standard.string(forKey: "screenshotScene") ?? ""
        if value.hasSuffix("_ja") { value = String(value.dropLast(3)) }
        return value.isEmpty || value == "launch" ? nil : value
    }

    static var forcesJapanese: Bool {
        UserDefaults.standard.string(forKey: "screenshotScene")?.hasSuffix("_ja") ?? false
    }

    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    static var isFreshUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestFresh") }

    static let shared: AppModel = makeModel()

    /// 撮影の日（決まった日にして、毎回同じ旅になるように）
    static func stageDate() -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 20, minute: 0)) ?? Date()
    }

    static func makeModel() -> AppModel {
        Lang.forcedJapanese = forcesJapanese
        if isFreshUITest {
            // シートの出入りの動きを止める（閉じかけのシートの下で、主なボタンが「押せない」と判定されないように）
            UIView.setAnimationsEnabled(false)
            let model = AppModel(persists: false, now: stageDate())
            model.uiTest = true
            model.soundOn = false
            return model
        }
        guard isDemo || scene != nil else { return AppModel() }
        let model = AppModel(persists: false, now: stageDate())
        model.still = scene != nil
        model.soundOn = isDemo
        let name = scene ?? ""
        model.onboarded = !name.hasPrefix("onboarding")
        model.onboardingPage = name == "onboarding2" ? 1 : (name == "onboarding3" ? 2 : 0)
        if name != "empty" && !name.hasPrefix("onboarding") {
            model.save = sampleSave(model)
        }
        return model
    }

    /// 見本：遊んで 6 日目くらい。今日の旅は 2 区間を終えた
    static func sampleSave(_ model: AppModel) -> SaveData {
        var s = SaveData()
        s.tutorialDone = true
        var rng = SeededRandom(seed: 42)
        for back in (1...6).reversed() where back != 4 {
            let day = Days.offset(model.now, days: -back, calendar: model.calendar)
            let yesterday = Days.offset(model.now, days: -back - 1, calendar: model.calendar)
            let j = Journey.daily(day)
            for sky in j.skies {
                var winds = sky.solutionWinds
                if rng.int(3) == 0, let k = winds.keys.sorted().first { winds[k] = nil }
                let birds = s.runs[JourneyKind.daily(day).key]?.birds ?? Journey.flock
                let lost = s.runs[JourneyKind.daily(day).key]?.lostBefore ?? 0
                let r = Flight.run(sky, winds: winds, birds: birds, strays: Strays.place(lost: lost, in: sky))
                s.finishSection(.daily(day), result: r, species: j.species.id, today: day, yesterday: yesterday)
            }
        }
        // 今日：2 区間を終えた
        let today = model.todayJourney
        for sky in today.skies.prefix(2) {
            let r = Flight.run(sky, winds: sky.solutionWinds, birds: Journey.flock)
            s.finishSection(.daily(model.today), result: r, species: today.species.id, today: model.today, yesterday: model.yesterday)
        }
        s.routeBest[0] = 10
        return s
    }

    /// 解き方の風を、最初の n 個だけ置く
    static func placeSolution(_ model: AppModel, count: Int) {
        for (c, k) in model.sky.solution.prefix(count) {
            if let w = Wind(rawValue: k) { model.winds[c] = w }
        }
    }

    /// 飛ぶ途中で止めた絵
    static func freezeFlight(_ model: AppModel, at fraction: Double) {
        let r = Flight.run(model.sky, winds: model.winds, birds: model.run.birds, strays: model.strays)
        model.flight = r
        model.tick = max(1, Int(Double(r.ticks.count - 1) * fraction))
        model.flying = true
    }

    /// 迷い鳥が待つ区間：前の区間で 3 羽はぐれた
    static func withStrays(_ model: AppModel) {
        var run = model.run
        run.birds = 9
        run.lostBefore = 3
        model.run = run
    }

    static func run(_ model: AppModel) async {
        if isDemo {
            await Demo.play(model)
            return
        }
        guard let scene else { return }
        if scene.hasPrefix("onboarding") { return }
        switch scene {
        case "tutorial":
            model.save = SaveData()
            model.begin(.tutorial)
        case "play", "wide":
            model.begin(.daily(model.today))
            placeSolution(model, count: 2)
            model.banner = tr("風はタップで向きが変わる：上 → 下 → 追い風 → 外す", "Tap a wind to turn it: up → down → tail → off")
        case "flight":
            model.begin(.daily(model.today))
            placeSolution(model, count: 99)
            freezeFlight(model, at: 0.45)
        case "strays":
            model.begin(.daily(model.today))
            withStrays(model)
            model.banner = trf("はぐれた %d 羽が空で待っています。群れを通らせて拾おう", "%d lost birds are waiting. Fly through them to pick them up", model.waiting)
            placeSolution(model, count: 1)
        case "hawk":
            // 鷹のいる区間（決まった旅 1 の 4 区間目）
            model.forcePro = true
            model.begin(.route(1))
            var run = model.run
            run.section = 3
            model.run = run
            model.banner = tr("鷹は、まわりに仲間がいない 3 羽以下の群れを狙う", "The hawk hunts bunches of 3 or fewer with no neighbors")
        case "lost":
            model.begin(.daily(model.today))
            placeSolution(model, count: max(0, model.sky.solution.count - 1))
            model.land(Flight.run(model.sky, winds: model.winds, birds: model.run.birds))
        case "result":
            model.begin(.daily(model.today))
            placeSolution(model, count: 99)
            let r = Flight.run(model.sky, winds: model.winds, birds: model.run.birds)
            model.flight = r
            model.tick = r.ticks.count - 1
            model.land(r)
        case "journey":
            // 7 区間目を終えたところ（旅の終わり）
            model.begin(.daily(model.today))
            var run = model.run
            run.section = 6
            run.birds = 11
            run.stars = [3, 3, 2, 3, 3, 3]
            model.run = run
            var s = model.save
            s.runs[JourneyKind.daily(model.today).key] = run
            model.save = s
            placeSolution(model, count: 99)
            model.land(Flight.run(model.sky, winds: model.winds, birds: run.birds))
        case "pro":
            model.forcePro = true
            model.begin(.route(2))
            placeSolution(model, count: 2)
        case "journeys": model.activeSheet = .journeys
        case "birds": model.activeSheet = .birds
        case "settings": model.activeSheet = .settings
        case "paywall": model.activeSheet = .paywall
        case "howto": model.activeSheet = .howto
        default: break
        }
    }
}

/// デモの再生（YouTube の録画用。人の操作なしで約 18 秒）
/// ホームの見本 → 今日の空に風を 1 つずつ置く → 群れが風に乗って雷雲と鷹をよけ、全員が休み場に着く
@MainActor
enum Demo {
    static func play(_ model: AppModel) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
        model.onboarded = true
        await wait(2.4)
        model.begin(.daily(model.today))
        await wait(1.2)
        for (c, k) in model.sky.solution {
            model.tap(cell: c)
            await wait(0.35)
            var w = Wind.up
            while w.rawValue != k, let n = w.next {
                model.tap(cell: c)
                w = n
                await wait(0.3)
            }
            await wait(0.3)
        }
        await wait(0.6)
        model.fly()
    }
}
