import SwiftUI

/// 遊ぶ画面：上に区間の名前と羽数、まん中に空の盤、その下に風の残りと迷い鳥、下に「風を外す・飛ばす」（下に固定）。
/// 広い画面（Duo の内側・size class regular）では、左に空、右に旅の地図（7 区間）と鳥の残り
struct PlayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            HighSky(tier: model.sky.tier).equatable()
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 18) {
                    VStack(spacing: 10) {
                        topBar
                        bannerView
                        board
                        WindInfo()
                        SkyLegend()
                        Spacer(minLength: 0)
                    }
                    VStack(spacing: 14) {
                        RouteMap(run: model.run, journey: model.journey, detailed: true)
                            .cloudCard()
                        Spacer(minLength: 0)
                        controls
                    }
                    .frame(width: 300)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 8) {
                    topBar
                    bannerView
                    board
                    WindInfo()
                    RouteMap(run: model.run, journey: model.journey, detailed: false)
                        .padding(.horizontal, 4)
                    // 画面の高さが足りない（Duo の外側）ときは、説明だけスクロールにして下のボタンに重ねない
                    ScrollView {
                        SkyLegend()
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: .infinity, alignment: .top)
                }
                .padding(.horizontal, 8)
                .padding(.top, 6)
                .safeAreaInset(edge: .bottom) {
                    controls
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 6)
                        .background(BottomFade(color: Theme.sky(model.sky.tier).1))
                }
            }
        }
    }

    private var lightText: Color { Theme.ink }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { model.quit() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.cloud))
            }
            .accessibilityLabel(tr("ホームへ戻る", "Back to home"))
            .accessibilityIdentifier(model.activeSheet == nil ? "main.quit" : "")
            VStack(alignment: .leading, spacing: 1) {
                Text(model.title)
                    .font(Theme.label(12, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.8))
                Text(model.journey.kind == .tutorial ? tr("北の湿地", "Northern marsh") : trf("%@ · %d / 7", "%@ · %d of 7", model.region.name, model.run.section + 1))
                    .font(Theme.title(19))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                BirdArt(species: model.journey.species, plumage: model.save.plumage, flap: 0.3, size: 26)
                Text(verbatim: "\(model.run.birds)")
                    .font(Theme.number(22))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text(verbatim: "/ 12")
                    .font(Theme.label(12, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.75))
            }
            .padding(.horizontal, 10)
            .frame(height: 44)
            .background(Capsule().fill(Theme.cloud))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("群れ %d 羽", "Flock: %d birds", model.run.birds))
        }
    }

    private var bannerView: some View {
        Text(model.banner ?? " ")
            .font(Theme.body(13))
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 38)
            .padding(.horizontal, 10)
            .background(Capsule(style: .continuous).fill(model.banner == nil ? Color.clear : Theme.cloud.opacity(0.92)))
            .animation(model.still || model.uiTest ? nil : .easeOut(duration: 0.2), value: model.banner)
    }

    private var board: some View {
        GeometryReader { box in
            let geo = BoardGeo.fitting(in: box.size)
            SkyBoard(geo: geo)
                .shadow(color: Theme.highDeep.opacity(0.25), radius: 10, y: 4)
                .frame(width: box.size.width, height: box.size.height, alignment: .top)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(boardLabel)
                .accessibilityIdentifier("board")
        }
        .aspectRatio(CGFloat(Sky.width) / (CGFloat(Sky.height) + BoardGeo.groundRatio), contentMode: .fit)
        .frame(maxWidth: .infinity)
        .layoutPriority(1)
    }

    private var boardLabel: String {
        trf("空の盤。休み場は右の端の %d〜%d 段目。置いた風 %d", "Sky board. Rest stop: rows %d to %d on the right. Winds placed: %d",
            model.sky.restTop + 1, model.sky.restBot + 1, model.winds.count)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button { model.clearWinds() } label: {
                Label(tr("風を外す", "Clear"), systemImage: "wind")
            }
            .buttonStyle(SkyButtonStyle())
            .frame(maxWidth: .infinity)
            // 押せない状態でも disabled にしない（UI テストで「押せない」と判定されないように。押しても何もしない）
            .opacity(model.winds.isEmpty || model.flight != nil ? 0.6 : 1)
            .accessibilityIdentifier(model.activeSheet == nil ? "main.clear" : "")
            Button { model.fly() } label: {
                Label(model.flying ? tr("飛んでいます", "Flying…") : tr("飛ばす", "Fly"), systemImage: "bird.fill")
            }
            .buttonStyle(SkyButtonStyle(prominent: true))
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(model.activeSheet == nil ? "main.fly" : "")
        }
    }
}

/// 風の残り・迷い鳥・決まりの小さな凡例
struct WindInfo: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                Image(systemName: "wind").font(.system(size: 13, weight: .bold))
                if model.unlimited {
                    Text(tr("風 いくつでも", "Winds: unlimited")).font(Theme.label(13, .bold))
                } else {
                    Text(tr("風", "Winds")).font(Theme.label(13, .bold))
                    ForEach(0..<model.sky.limit, id: \.self) { i in
                        Circle()
                            .fill(i < model.windsLeft ? Theme.cloud : Theme.ink.opacity(0.25))
                            .overlay(Circle().stroke(Theme.ink.opacity(0.5), lineWidth: 1))
                            .frame(width: 11, height: 11)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("置ける風 あと %d", "Winds left: %d", model.windsLeft))
            Spacer(minLength: 4)
            if model.waiting > 0 {
                Label(trf("迷い鳥 %d", "Lost birds: %d", model.waiting), systemImage: "sparkles")
                    .font(Theme.label(12, .bold))
            }
            Text(tr("タップ：上 → 下 → 追い風", "Tap: up → down → tail"))
                .font(Theme.label(11, .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 12)
        .frame(minHeight: 36)
        .background(Capsule(style: .continuous).fill(Theme.cloud.opacity(0.9)))
    }
}

/// 旅の地図：7 区間を北から南へ。いまの区間に群れ、終えた区間に星
struct RouteMap: View {
    let run: JourneyRun
    let journey: Journey
    let detailed: Bool

    var body: some View {
        if detailed {
            VStack(alignment: .leading, spacing: 10) {
                SmallCaps(text: tr("旅の地図", "Route"))
                ForEach(0..<journey.skies.count, id: \.self) { i in
                    HStack(spacing: 10) {
                        stop(i).frame(width: 26)
                        Text((Region(rawValue: journey.skies[i].tier) ?? .marsh).name)
                            .font(Theme.label(14, i == run.section ? .heavy : .semibold))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 0)
                        if i < run.stars.count { StarRow(stars: run.stars[i], size: 11) }
                    }
                }
                Divider()
                HStack {
                    Text(tr("巻き戻し", "Rewinds")).font(Theme.label(13)).foregroundStyle(Theme.inkSoft)
                    Spacer()
                    Text(verbatim: "\(max(0, AppModel.rewindsPerJourney - run.rewindsUsed))").font(Theme.number(20)).foregroundStyle(Theme.ink)
                }
            }
        } else {
            HStack(spacing: 0) {
                ForEach(0..<journey.skies.count, id: \.self) { i in
                    if i > 0 {
                        Rectangle().fill(i <= run.section ? Theme.sun : Theme.cloud.opacity(0.7)).frame(height: 3)
                    }
                    stop(i)
                }
            }
            .frame(height: 30)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("旅の %d 区間目 / 7", "Leg %d of 7", run.section + 1))
        }
    }

    private func stop(_ i: Int) -> some View {
        ZStack {
            Circle().fill(i < run.section ? Theme.sun : (i == run.section ? Theme.cloud : Theme.cloud.opacity(0.55)))
                .frame(width: i == run.section ? 26 : 16, height: i == run.section ? 26 : 16)
                .overlay(Circle().stroke(i == run.section ? Theme.sunDeep : Color.clear, lineWidth: 2))
            if i == run.section {
                BirdArt(species: journey.species, flap: 0.3, size: 20)
            } else if i == journey.skies.count - 1 {
                Image(systemName: "drop.fill").font(.system(size: 8, weight: .bold)).foregroundStyle(Theme.rest)
            }
        }
    }
}

/// 背景：高い空（区間の色のグラデーションと大きな雲）。変わらないので 1 回だけ描く
struct HighSky: View, Equatable {
    let tier: Int

    var body: some View {
        Canvas { ctx, size in
            let (top, bottom) = Theme.sky(tier)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var rng = SeededRandom(seed: UInt64(77 + tier))
            for _ in 0..<5 {
                let w = size.width * CGFloat(0.45 + rng.double() * 0.4)
                let r = CGRect(x: CGFloat(rng.double()) * size.width - w / 3, y: CGFloat(rng.double()) * size.height, width: w, height: w * 0.4)
                ctx.fill(CloudShape().path(in: r), with: .color(.white.opacity(0.25)))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// この区間の空にあるもの（雷雲・鷹・山・上昇気流・休み場）の短い説明
struct SkyLegend: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let sky = model.sky
        let rows = items(sky)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows.indices, id: \.self) { i in
                HStack(spacing: 10) {
                    rows[i].0.frame(width: 30, height: 26)
                    Text(rows[i].1)
                        .font(Theme.body(13))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.cloud.opacity(0.88)))
        .accessibilityElement(children: .combine)
    }

    private func items(_ sky: Sky) -> [(AnyView, String)] {
        var out: [(AnyView, String)] = []
        out.append((AnyView(Capsule().fill(Theme.rest).frame(width: 7, height: 24)),
                    tr("右の端の緑の帯が休み場。その段から抜けた鳥だけが着く", "Only birds leaving through the green band on the right make it")))
        if (0..<sky.cells).contains(where: sky.isCloud) {
            out.append((AnyView(CloudShape().fill(Theme.storm).frame(width: 30, height: 20)),
                        tr("雷雲を通ると、群れから 1 羽はぐれる", "Flying through a storm cloud loses one bird")))
        }
        if !sky.hawks.isEmpty {
            out.append((AnyView(HawkShape().fill(Theme.hawk).frame(width: 28, height: 22)),
                        tr("鷹は点線の中で、まわりに仲間のいない 3 羽以下の群れから 1 羽さらう", "Inside the dotted area, the hawk takes one bird from a lone bunch of 3 or fewer")))
        }
        if (0..<sky.cells).contains(where: sky.isMountain) {
            out.append((AnyView(Image(systemName: "mountain.2.fill").font(.system(size: 17)).foregroundStyle(Theme.mountainDeep)),
                        tr("山にぶつかると、その場で 1 段上がる", "Hitting a mountain lifts the bunch one row in place")))
        }
        if (0..<sky.cells).contains(where: sky.isUpdraft) {
            out.append((AnyView(Image(systemName: "arrow.up.circle.fill").font(.system(size: 18)).foregroundStyle(Theme.sunDeep)),
                        tr("上昇気流は、置かなくても上へ運ぶ", "Thermals lift birds up on their own")))
        }
        if model.waiting > 0 {
            out.append((AnyView(Image(systemName: "sparkles").font(.system(size: 17)).foregroundStyle(Theme.sunDeep)),
                        tr("前の区間ではぐれた鳥。通ると群れに戻る", "Birds lost last leg. Fly through to bring them back")))
        }
        return out
    }
}

/// 下に固定したボタンの下地（空の色へなじむ帯。スクロールした文字がボタンの間から見えないように）
struct BottomFade: View {
    let color: Color
    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [color.opacity(0), color], startPoint: .top, endPoint: .bottom).frame(height: 14)
            color
        }
        .padding(.top, -14)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
