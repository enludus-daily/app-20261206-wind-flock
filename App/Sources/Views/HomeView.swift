import SwiftUI

/// ホーム：今日の旅（日付で決まる鳥と 7 区間）・続けた日・南へ連れていった鳥・出会った鳥。
/// 主なボタン「今日の旅に出る」は下に固定
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            HighSky(tier: 2).equatable()
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 20) {
                    VStack(spacing: 16) {
                        header
                        todayCard
                        Spacer(minLength: 0)
                        startButton
                    }
                    VStack(spacing: 16) {
                        menuRow
                        statsRow
                        flockBook
                        Spacer(minLength: 0)
                    }
                }
                .padding(20)
            } else {
                VStack(spacing: 10) {
                    // 見出しとメニューはスクロールの外に固定する（スクロールの中のボタンが「押せない」と判定されないように）
                    header
                    menuRow
                    ScrollView {
                        VStack(spacing: 14) {
                            todayCard
                            statsRow
                            flockBook
                        }
                        .padding(.bottom, 12)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .safeAreaInset(edge: .bottom) {
                    startButton
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 6)
                        .background(BottomFade(color: Theme.sky(2).1))
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                SmallCaps(text: tr("風で群れを南へ", "Guide the flock south"), color: Theme.ink.opacity(0.75))
                Text(tr("わたりかぜ", "Flockwind"))
                    .font(Theme.title(34))
                    .kerning(-0.5)
                    .foregroundStyle(Theme.ink)
                Text(tr("鳥は自分では曲がらない。風を置いて導く", "Birds never turn on their own. Your winds do"))
                    .font(Theme.body(13))
                    .foregroundStyle(Theme.ink.opacity(0.85))
            }
            Spacer(minLength: 0)
            ZStack {
                Circle().fill(Theme.sunLight.opacity(0.8)).frame(width: 64, height: 64)
                BirdArt(species: model.todayJourney.species, plumage: model.save.plumage, flap: 0.15, size: 54)
            }
            .accessibilityHidden(true)
        }
        .padding(.top, 6)
    }

    private var todayCard: some View {
        let j = model.todayJourney
        let run = model.todayRun
        let rec = model.save.days[model.today]
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("今日の旅", "Today's journey"))
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Label(model.save.streak > 0 ? trf("%d 日つづけて", "%d-day streak", model.save.streak) : tr("今日から続けよう", "Start a streak today"), systemImage: "flame.fill")
                    .font(Theme.label(12, .bold))
                    .foregroundStyle(Theme.sunDeep)
            }
            HStack(spacing: 12) {
                BirdArt(species: j.species, plumage: model.save.plumage, flap: 0.6, size: 44)
                    .padding(6)
                    .background(Circle().fill(Theme.mist))
                VStack(alignment: .leading, spacing: 2) {
                    Text(j.species.name).font(Theme.label(16, .bold)).foregroundStyle(Theme.ink)
                    Text(j.species.note).font(Theme.body(12)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
                }
            }
            RouteMap(run: run, journey: j, detailed: false)
            HStack(spacing: 6) {
                Text(tr("北の湿地", "Northern marsh")).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                Spacer()
                Text(tr("南の湖", "Southern lake")).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
            }
            Text(status(run: run, rec: rec))
                .font(Theme.body(13))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cloudCard()
    }

    private func status(run: JourneyRun, rec: DayRecord?) -> String {
        if let rec {
            return trf("今日は %d 羽を南の湖へ連れていきました。明日は別の鳥と別の空です", "You brought %d birds to the southern lake today. New birds and skies tomorrow", rec.birds)
        }
        if run.section == 0 {
            return tr("12 羽の群れを、7 つの空をこえて南の湖へ。風の数には限りがあります", "Lead 12 birds across 7 skies to the southern lake. Winds are limited")
        }
        return trf("%d 区間目へ。群れは %d 羽", "On to leg %d. %d birds in the flock", run.section + 1, run.birds)
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            stat(value: model.save.birdsHome, label: tr("南へ着いた鳥", "Birds home"), icon: "bird.fill")
            stat(value: model.save.days.count, label: tr("旅をした日", "Journey days"), icon: "calendar")
            stat(value: model.save.rescued, label: tr("拾った迷い鳥", "Strays rescued"), icon: "sparkles")
        }
    }

    private func stat(value: Int, label: String, icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.sunDeep)
            Text(verbatim: "\(value)").font(Theme.number(24)).foregroundStyle(Theme.ink)
            Text(label).font(Theme.label(11)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.cloud.opacity(0.92)))
        .accessibilityElement(children: .combine)
    }

    /// 出会った鳥（12 種）
    private var flockBook: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("出会った鳥", "Birds you've met"))
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(verbatim: "\(model.save.seen.count) / \(Species.all.count)").font(Theme.number(15)).foregroundStyle(Theme.inkSoft)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 8) {
                ForEach(Species.all) { sp in
                    let seen = model.save.seen.contains(sp.id)
                    BirdArt(species: sp, flap: 0.4, size: 34)
                        .opacity(seen ? 1 : 0.18)
                        .frame(height: 38)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous).fill(Theme.mist))
                }
            }
            Text(model.save.seen.isEmpty
                 ? tr("毎日の旅で、日ごとにちがう鳥の群れを導きます", "Each day's journey brings a different kind of bird")
                 : tr("毎日の旅で、まだ出会っていない鳥がやってきます", "New kinds of birds arrive on daily journeys"))
                .font(Theme.body(12))
                .foregroundStyle(Theme.inkSoft)
        }
        .cloudCard()
        .accessibilityElement(children: .combine)
    }

    private var menuRow: some View {
        HStack(spacing: 10) {
            menuButton(tr("旅の一覧", "Journeys"), icon: "map", id: "main.journeys") { model.activeSheet = .journeys }
            menuButton(tr("鳥の図鑑", "Birds"), icon: "book.closed", id: "main.birds") { model.activeSheet = .birds }
            menuButton(tr("設定", "Settings"), icon: "gearshape", id: "main.settings") { model.activeSheet = .settings }
        }
    }

    private func menuButton(_ title: String, icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            model.pressTick += 1
            Sound.play(.tap, on: model.soundOn)
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 16, weight: .bold))
                Text(title).font(Theme.label(12, .bold))
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.cloud.opacity(0.92)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(model.activeSheet == nil ? id : "")
    }

    private var startButton: some View {
        let run = model.todayRun
        let title: String
        if model.save.days[model.today] != nil {
            title = tr("ほかの旅へ", "More journeys")
        } else if !model.save.tutorialDone && model.save.runs.isEmpty {
            title = tr("はじめての風を置く", "Place your first wind")
        } else if run.section == 0 {
            title = tr("今日の旅に出る", "Start today's journey")
        } else {
            title = trf("つづき（%d / 7 区間目）", "Continue (leg %d of 7)", run.section + 1)
        }
        return Button { model.startToday() } label: {
            Label(title, systemImage: "bird.fill")
        }
        .buttonStyle(SkyButtonStyle(prominent: true))
        .accessibilityIdentifier(model.activeSheet == nil ? "main.today" : "")
    }
}
