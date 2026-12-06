import StoreKit
import SwiftUI

struct SheetContent: View {
    let sheet: SheetKind
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.mist, Theme.cloud], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            switch sheet {
            case .result: ResultSheet()
            case .journeys: JourneysSheet()
            case .birds: BirdsSheet()
            case .settings: SettingsSheet()
            case .paywall: PaywallSheet()
            case .howto: HowtoSheet()
            }
        }
    }
}

/// シートの見出しと閉じる
struct SheetHeader: View {
    @Environment(AppModel.self) private var model
    let title: String
    var detail: String? = nil
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.title(26)).foregroundStyle(Theme.ink)
                if let detail { Text(detail).font(Theme.body(13)).foregroundStyle(Theme.inkSoft) }
            }
            Spacer()
            Button { model.activeSheet = nil } label: {
                Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.cloudShade.opacity(0.7)))
            }
            .accessibilityLabel(tr("閉じる", "Close"))
            .accessibilityIdentifier("main.close")
        }
    }
}

/// 白い雲の札
struct Plate<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Color.white))
            .shadow(color: Theme.highDeep.opacity(0.08), radius: 8, y: 3)
    }
}

// MARK: - 結果

struct ResultSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let s = model.summary {
            VStack(spacing: 14) {
                ScrollView {
                    VStack(spacing: 14) {
                        heading(s)
                        lakeArt(s)
                        numbers(s)
                        if s.journeyDone { journeyEnd(s) } else { nextHint(s) }
                    }
                }
                buttons(s)
            }
            .padding(20)
        } else {
            Color.clear
        }
    }

    private func heading(_ s: Summary) -> some View {
        VStack(spacing: 6) {
            SmallCaps(text: s.kind == .tutorial ? tr("はじめての風", "Your first wind") : trf("%@ · %d / 7", "%@ · %d of 7", s.region.name, s.section + 1))
            Text(headline(s))
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            StarRow(stars: s.stars, size: 24)
        }
        .frame(maxWidth: .infinity)
    }

    private func headline(_ s: Summary) -> String {
        if s.journeyDone && s.birds > 0 { return tr("南の湖に着いた！", "Home at the southern lake!") }
        if s.birds == 0 { return tr("群れが散ってしまった", "The flock scattered") }
        switch s.stars {
        case 3: return s.result.picked > 0 ? tr("全員そろって、迷い鳥も拾えた", "Everyone made it, strays too") : tr("全員そろって着いた", "Everyone made it")
        case 2: return tr("あと少しで全員", "Almost everyone")
        default: return tr("群れが減ってしまった", "The flock got smaller")
        }
    }

    /// 休み場に降りた鳥を並べる
    private func lakeArt(_ s: Summary) -> some View {
        let sp = model.journey.species
        return ZStack {
            RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous)
                .fill(LinearGradient(colors: [Theme.sky(s.region.rawValue).0, Theme.sky(s.region.rawValue).1], startPoint: .top, endPoint: .bottom))
            Ellipse().fill(Color(hex: 0x8FB7CF)).frame(height: 54).frame(maxHeight: .infinity, alignment: .bottom).padding(.horizontal, 20).padding(.bottom, 10)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 6), spacing: 4) {
                ForEach(0..<12, id: \.self) { i in
                    BirdArt(species: sp, plumage: model.save.plumage, flap: i % 2 == 0 ? 0.2 : 0.7, size: 34)
                        .opacity(i < s.result.arrived ? 1 : 0.15)
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 140)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("%d 羽が着いた", "%d birds arrived", s.result.arrived))
    }

    private func numbers(_ s: Summary) -> some View {
        HStack(spacing: 8) {
            cell("\(s.result.arrived)", tr("着いた", "Arrived"), Theme.rest)
            cell("\(s.result.cloud)", tr("雷雲で", "Storms"), Theme.storm)
            cell("\(s.result.hawk)", tr("鷹に", "Hawk"), Theme.hawk)
            cell("\(s.result.missed)", tr("通りすぎ", "Overshot"), Theme.inkSoft)
            cell("\(s.result.picked)", tr("拾った", "Rescued"), Theme.sunDeep)
        }
    }

    private func cell(_ v: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: v).font(Theme.number(22)).foregroundStyle(color)
            Text(label).font(Theme.label(10)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous).fill(Color.white))
        .accessibilityElement(children: .combine)
    }

    private func nextHint(_ s: Summary) -> some View {
        Plate {
            VStack(alignment: .leading, spacing: 6) {
                if s.result.lost > 0 {
                    Text(trf("はぐれた %d 羽は、次の空で待っています。通れば群れに戻ります", "The %d lost birds will wait in the next sky. Fly through to get them back", s.result.lost))
                        .font(Theme.body(14)).foregroundStyle(Theme.ink)
                    if s.canRewind {
                        Text(trf("巻き戻して置き直すこともできます（この旅であと %d 回）", "Or rewind and try again (%d left this journey)", model.rewindsLeft))
                            .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                    }
                } else {
                    Text(trf("次は %@。群れは %d 羽", "Next: %@. %d birds in the flock", (Region(rawValue: min(6, s.region.rawValue + 1)) ?? .lake).name, s.birds))
                        .font(Theme.body(14)).foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private func journeyEnd(_ s: Summary) -> some View {
        Plate {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(trf("旅の結果：%d / 12 羽", "Journey: %d of 12 birds", s.birds)).font(Theme.title(18)).foregroundStyle(Theme.ink)
                    Spacer()
                    StarRow(stars: Stars.journey(birds: s.birds), size: 16)
                }
                if s.kind != .tutorial {
                    HStack(spacing: 4) {
                        ForEach(s.journeyStars.indices, id: \.self) { i in
                            VStack(spacing: 2) {
                                Text(verbatim: "\(i + 1)").font(Theme.label(10)).foregroundStyle(Theme.inkSoft)
                                Image(systemName: s.journeyStars[i] == 3 ? "star.fill" : "star.leadinghalf.filled")
                                    .font(.system(size: 12)).foregroundStyle(s.journeyStars[i] == 3 ? Theme.sun : Theme.inkSoft)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                if case .daily(let day) = s.kind {
                    ShareLink(item: trf("わたりかぜ %@：%@ の群れ %d / 12 羽が南の湖に着いた %@", "Flockwind %1$@: %3$d of 12 birds (%2$@) reached the southern lake %4$@",
                                        day, model.journey.species.name, s.birds, String(repeating: "🐦", count: max(0, min(12, s.birds))))) {
                        Label(tr("旅の結果を送る", "Share the result"), systemImage: "square.and.arrow.up")
                            .font(Theme.label(13, .bold))
                    }
                    .foregroundStyle(Theme.high)
                    Label(trf("%d 日つづけて旅をしています", "%d-day journey streak", s.streak), systemImage: "flame.fill")
                        .font(Theme.label(14, .bold)).foregroundStyle(Theme.sunDeep)
                    Text(tr("明日は別の鳥と、別の 7 つの空です", "Tomorrow brings new birds and seven new skies"))
                        .font(Theme.body(13)).foregroundStyle(Theme.inkSoft)
                }
                if s.kind == .tutorial {
                    Text(tr("このまま今日の旅（7 区間）へ出られます", "Next up: today's 7-leg journey"))
                        .font(Theme.body(13)).foregroundStyle(Theme.inkSoft)
                }
                if !model.isPro && s.kind != .tutorial {
                    Button { model.switchSheet(to: .paywall) } label: {
                        Label(tr("ほかの 3 つの旅と、過去 30 日の旅を見る", "See 3 more journeys and the last 30 days"), systemImage: "map")
                            .font(Theme.label(13, .bold))
                    }
                    .foregroundStyle(Theme.high)
                    .accessibilityIdentifier("result.pro")
                }
            }
        }
    }

    private func buttons(_ s: Summary) -> some View {
        HStack(spacing: 10) {
            if s.canRewind {
                Button { model.rewind() } label: { Label(tr("巻き戻す", "Rewind"), systemImage: "backward.fill") }
                    .buttonStyle(SkyButtonStyle())
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("main.rewind")
            }
            Button { model.next() } label: {
                Text(s.journeyDone ? (s.kind == .tutorial ? tr("今日の旅へ", "To today's journey") : tr("ホームへ", "Home")) : tr("次の空へ", "Next sky"))
            }
            .buttonStyle(SkyButtonStyle(prominent: true))
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("main.next")
        }
    }
}

// MARK: - 旅の一覧

struct JourneysSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("旅の一覧", "Journeys"), detail: tr("決まった 4 つの旅と、毎日の旅", "Four set journeys, plus a new one every day"))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Journey.routes, id: \.id) { r in routeRow(r) }
                    HStack {
                        SmallCaps(text: tr("過去 30 日の旅", "The last 30 days of journeys"))
                        Spacer()
                        if !model.isPro { Label("Pro", systemImage: "lock.fill").font(Theme.label(11, .bold)).foregroundStyle(Theme.sunDeep) }
                    }
                    .padding(.top, 6)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(model.pastDays, id: \.self) { d in dayTile(d) }
                    }
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
    }

    private func routeRow(_ r: Journey.Route) -> some View {
        let sp = Species.all[r.species]
        let best = model.save.routeBest[r.id]
        let run = model.save.runs[JourneyKind.route(r.id).key]
        let locked = r.pro && !model.isPro
        return Button { model.startRoute(r.id) } label: {
            HStack(spacing: 12) {
                BirdArt(species: sp, plumage: model.save.plumage, flap: 0.5, size: 44)
                    .padding(6)
                    .background(Circle().fill(Theme.mist))
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.name).font(Theme.label(16, .bold)).foregroundStyle(Theme.ink)
                    Text(sp.name).font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                    if let run, !run.done, run.section > 0 {
                        Text(trf("%d / 7 区間目から", "Resume at leg %d of 7", run.section + 1)).font(Theme.label(11)).foregroundStyle(Theme.high)
                    }
                }
                Spacer()
                if locked {
                    Image(systemName: "lock.fill").foregroundStyle(Theme.sunDeep)
                } else if let best {
                    VStack(alignment: .trailing, spacing: 2) {
                        StarRow(stars: Stars.journey(birds: best), size: 11)
                        Text(trf("最高 %d 羽", "Best: %d", best)).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                    }
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Color.white))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("route.\(r.id)")
    }

    private func dayTile(_ d: String) -> some View {
        let rec = model.save.days[d]
        let sp = Journey.daily(d).species
        return Button { model.startPast(d) } label: {
            VStack(spacing: 3) {
                Text(String(d.suffix(5)).replacingOccurrences(of: "-", with: "/")).font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
                BirdArt(species: sp, flap: 0.4, size: 30).opacity(rec == nil ? 0.45 : 1)
                if let rec {
                    Text(trf("%d 羽", "%d birds", rec.birds)).font(Theme.label(11, .bold)).foregroundStyle(Theme.ink)
                } else {
                    Text(verbatim: "—").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous).fill(Color.white))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 図鑑

struct BirdsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("鳥の図鑑", "Birds"), detail: trf("出会った鳥 %d / %d", "Met %d of %d", model.save.seen.count, Species.all.count))
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Species.all) { sp in card(sp) }
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
    }

    private func card(_ sp: Species) -> some View {
        let seen = model.save.seen.contains(sp.id)
        let shape = [tr("V 字", "V shape"), tr("ばらけた群れ", "Loose flock"), tr("ななめの列", "Slanting line"), tr("2 つのかたまり", "Two bunches")][sp.pattern]
        return VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous).fill(LinearGradient(colors: [Theme.sky(2).0, Theme.sky(2).1], startPoint: .top, endPoint: .bottom))
                BirdArt(species: sp, plumage: seen ? model.save.plumage : 0, flap: 0.3, size: 64)
                    .saturation(seen ? 1 : 0)
                    .opacity(seen ? 1 : 0.3)
            }
            .frame(height: 84)
            Text(seen ? sp.name : tr("まだ出会っていない", "Not met yet")).font(Theme.label(14, .bold)).foregroundStyle(Theme.ink).lineLimit(2).minimumScaleFactor(0.8)
            Text(shape).font(Theme.label(11)).foregroundStyle(Theme.high)
            Text(seen ? sp.note : tr("毎日の旅か、ほかの旅でやってきます", "Arrives on a daily or set journey"))
                .font(Theme.body(11)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Color.white))
    }
}

// MARK: - 設定

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("設定", "Settings"))
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Plate {
                        VStack(spacing: 6) {
                            Toggle(tr("効果音", "Sound effects"), isOn: $model.soundOn)
                            Toggle(tr("振動", "Haptics"), isOn: $model.hapticsOn)
                            Toggle(isOn: Binding(get: { model.relaxed && model.isPro }, set: { v in
                                if model.isPro { model.relaxed = v } else { model.switchSheet(to: .paywall) }
                            })) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tr("のんびり（風も巻き戻しも無制限）", "Relaxed (unlimited winds & rewinds)"))
                                    Text(model.isPro ? tr("置ける風の数を気にせず、景色を楽しむ旅", "Enjoy the view without counting winds") : tr("Pro で使えます", "Available with Pro"))
                                        .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                                }
                            }
                        }
                        .font(Theme.label(15, .medium))
                        .foregroundStyle(Theme.ink)
                        .tint(Theme.rest)
                    }
                    SmallCaps(text: tr("羽の色", "Plumage"))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Plumage.all) { p in
                                Button { model.setPlumage(p.id) } label: {
                                    VStack(spacing: 4) {
                                        BirdArt(species: model.todayJourney.species, plumage: p.id, flap: 0.3, size: 44)
                                        Text(p.name).font(Theme.label(11)).foregroundStyle(Theme.ink).lineLimit(1)
                                        if p.id != 0 && !model.isPro { Image(systemName: "lock.fill").font(.system(size: 9)).foregroundStyle(Theme.sunDeep) }
                                    }
                                    .frame(width: 84, height: 96)
                                    .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Color.white))
                                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(model.save.plumage == p.id ? Theme.sun : Color.clear, lineWidth: 2))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Button { model.switchSheet(to: .howto) } label: { Label(tr("遊び方", "How to play"), systemImage: "questionmark.circle") }
                        .buttonStyle(SkyButtonStyle())
                    Button { model.switchSheet(to: .paywall) } label: { Label(model.isPro ? tr("Pro（購入済み）", "Pro (purchased)") : tr("Pro を見る", "See Pro"), systemImage: "sun.max.fill") }
                        .buttonStyle(SkyButtonStyle())
                        .accessibilityIdentifier("main.seePro")
                    Text(tr("記録はこの端末の中だけに保存します。集めて送ることはありません。", "Your progress stays on this device. Nothing is collected or sent."))
                        .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
    }
}

// MARK: - Pro

struct PaywallSheet: View {
    @Environment(AppModel.self) private var model
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("わたりかぜ Pro", "Flockwind Pro"), detail: tr("1 回の買い切り。広告もサブスクもありません", "One purchase. No ads, no subscription"))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    perk(AnyView(routeArt), tr("旅が 1 → 4 本（21 の空が増える）", "1 → 4 set journeys (21 more skies)"), tr("海をわたる・峠をこえる・島づたいに。どの空も全員で着ける", "Over the sea, through the passes, island hopping. Every sky can be cleared with all 12"))
                    perk(AnyView(calendarArt), tr("過去 30 日の旅", "The last 30 days of journeys"), tr("忙しかった日の鳥にも、あとから会える", "Meet the birds from days you missed"))
                    perk(AnyView(BirdArt(species: Species.all[0], plumage: 4, flap: 0.3, size: 48)), tr("羽の色 4 つ", "4 plumage colors"), tr("朝焼け・月夜・若葉・金の羽", "Sunrise, moonlight, new leaf, golden"))
                    perk(AnyView(Image(systemName: "wind").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.high)), tr("のんびりモード", "Relaxed mode"), tr("風も巻き戻しも無制限。景色をながめる旅もある", "Unlimited winds and rewinds, for slow sightseeing days"))
                    Text(tr("今日の旅・はじめての渡り・続けた日・鳥の図鑑は、ずっと無料です。", "Today's journey, First Migration, your streak and the bird guide stay free forever."))
                        .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                }
            }
            if let message { Text(message).font(Theme.body(13)).foregroundStyle(Theme.high) }
            buyButton
            Button(tr("購入を復元", "Restore purchases")) {
                Task {
                    busy = true
                    await model.purchases.restore()
                    model.syncPro()
                    busy = false
                    message = model.isPro ? tr("復元しました", "Restored") : tr("復元できる購入はありませんでした", "No purchases to restore")
                }
            }
            .font(Theme.label(14))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityIdentifier("paywall.restore")
        }
        .padding(20)
    }

    @ViewBuilder private var buyButton: some View {
        if model.isPro {
            Text(tr("Pro をお使いいただき、ありがとうございます", "Thanks for supporting Flockwind"))
                .font(Theme.label(15)).foregroundStyle(Theme.high).frame(maxWidth: .infinity)
        } else if let product = model.purchases.products.first {
            Button {
                Task {
                    busy = true
                    let r = await model.purchases.purchase(product)
                    busy = false
                    switch r {
                    case .purchased: message = tr("ありがとうございます！", "Thank you!"); model.syncPro()
                    case .pending: message = tr("承認を待っています", "Waiting for approval")
                    case .failed: message = tr("購入できませんでした。時間をおいてもう一度", "Purchase failed. Please try again later")
                    case .cancelled: break
                    }
                }
            } label: {
                Text(trf("%@ で Pro にする", "Get Pro for %@", product.displayPrice))
            }
            .buttonStyle(SkyButtonStyle(prominent: true))
            .disabled(busy)
            .accessibilityIdentifier("paywall.buy")
        } else {
            VStack(spacing: 4) {
                Text(model.purchases.loadState == .loading ? tr("読み込み中…", "Loading…") : tr("いまは購入できません", "Purchases aren't available right now"))
                    .font(Theme.label(14)).foregroundStyle(Theme.ink)
                Text(tr("通信のよい所で、あとで開き直してください。今日の旅はそのまま遊べます", "Try again later with a connection. Today's journey is still free to play"))
                    .font(Theme.body(12)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Color.white))
        }
    }

    private var routeArt: some View {
        HStack(spacing: 3) {
            ForEach([1, 3, 5], id: \.self) { t in
                RoundedRectangle(cornerRadius: 5).fill(LinearGradient(colors: [Theme.sky(t).0, Theme.sky(t).1], startPoint: .top, endPoint: .bottom))
            }
        }
        .padding(.vertical, 6)
    }

    private var calendarArt: some View {
        Canvas { ctx, size in
            for k in 0..<12 {
                let x = CGFloat(k % 4) * size.width / 4 + 3, y = CGFloat(k / 4) * size.height / 3 + 3
                let r = CGRect(x: x, y: y, width: size.width / 4 - 6, height: size.height / 3 - 6)
                ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(k % 3 == 0 ? Theme.sun : Theme.cloudShade))
            }
        }
    }

    private func perk(_ art: AnyView, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            art.frame(width: 56, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.label(14, .bold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(Theme.body(12)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Color.white))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 遊び方

struct HowtoSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: tr("遊び方", "How to play"))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    row("bird.fill", tr("渡り鳥の群れは、左から右へまっすぐ飛ぶ。自分では向きを変えない", "The flock flies straight from left to right. It never turns on its own"))
                    row("hand.tap.fill", tr("空のマスをタップして風を置く。もう一度で向きが変わる：上 → 下 → 追い風 → 外す", "Tap a cell to place wind. Tap again to turn it: up → down → tailwind → off"))
                    row("arrow.up.right", tr("「上」「下」の風を通った群れは、ななめに 1 段動く。「追い風」は 2 マス進む", "Up and Down move a bunch one row diagonally. Tailwind carries it two cells"))
                    row("flag.checkered", tr("右の端の緑の帯（休み場）の段から抜けた鳥だけが着く", "Only birds leaving through the green band on the right arrive"))
                    row("cloud.bolt.fill", tr("雷雲を通ると 1 羽はぐれる。山にぶつかると 1 段上がる。上昇気流は勝手に上へ運ぶ", "Storm clouds lose a bird. Mountains lift you a row. Thermals lift on their own"))
                    row("exclamationmark.triangle.fill", tr("鷹は点線の中で、まわりに仲間がいない 3 羽以下の群れから 1 羽さらう。群れを寄せて守ろう", "Inside the dotted area, the hawk takes a bird from a lone bunch of 3 or fewer. Keep bunches close"))
                    row("sparkles", tr("はぐれた鳥は次の空で待っている。通れば群れに戻る", "Lost birds wait in the next sky. Fly through to bring them back"))
                    row("backward.fill", tr("巻き戻しは 1 つの旅に 2 回。7 つの空をこえて、何羽で南の湖に着けるか", "Two rewinds per journey. How many of the 12 reach the southern lake?"))
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
    }

    private func row(_ icon: String, _ text: String) -> some View {
        Plate {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(Theme.high).frame(width: 26)
                Text(text).font(Theme.body(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
