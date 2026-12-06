import SwiftUI

/// 案内 3 ページ（自前のページ送り。TabView のページ送りは撮影で黒い丸が出たため使わない）
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            HighSky(tier: [0, 2, 5][min(2, model.onboardingPage)])
            VStack(spacing: 0) {
                Group {
                    switch model.onboardingPage {
                    case 0:
                        page(art: AnyView(art1), kicker: tr("渡りの季節", "Migration season"),
                             title: tr("12 羽の群れを、南の湖へ", "Lead 12 birds to the southern lake"),
                             text: tr("渡り鳥は左から右へまっすぐ飛び、自分では曲がりません。7 つの空をこえて、何羽で着けるか。", "The flock flies straight from left to right and never turns on its own. Cross seven skies — how many will make it?"))
                    case 1:
                        page(art: AnyView(art2), kicker: tr("風を置く", "Place winds"),
                             title: tr("タップで風。もう一度で向きが変わる", "Tap for wind. Tap again to turn it"),
                             text: tr("上・下の風を通った群れはななめに 1 段動き、追い風は 2 マス進みます。置ける風の数には限りがあります。", "Up and Down shift a bunch one row; a tailwind carries it two cells. Winds are limited."))
                    default:
                        page(art: AnyView(art3), kicker: tr("空のこわいもの", "Dangers"),
                             title: tr("雷雲と鷹から群れを守る", "Guard the flock from storms and hawks"),
                             text: tr("雷雲を通ると 1 羽はぐれます。鷹は仲間から離れた小さな群れを狙います。はぐれた鳥は、次の空で拾えます。", "Storm clouds lose a bird. Hawks hunt small bunches that stray from the rest. Lost birds can be picked up in the next sky."))
                    }
                }
                .id(model.onboardingPage)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(i == model.onboardingPage ? Theme.ink : Theme.ink.opacity(0.25))
                            .frame(width: i == model.onboardingPage ? 22 : 8, height: 8)
                    }
                }
                .padding(.bottom, 14)
                .accessibilityHidden(true)
                Group {
                    if model.onboardingPage < 2 {
                        Button {
                            model.pressTick += 1
                            Sound.play(.tap, on: model.soundOn)
                            withAnimation(model.uiTest ? nil : .easeOut(duration: 0.3)) { model.onboardingPage += 1 }
                        } label: { Text(tr("次へ", "Next")) }
                        .buttonStyle(SkyButtonStyle(prominent: true))
                        .accessibilityIdentifier("main.onboardNext")
                    } else {
                        Button { model.finishOnboarding() } label: { Text(tr("空へ出る", "Take off")) }
                            .buttonStyle(SkyButtonStyle(prominent: true))
                            .accessibilityIdentifier("main.onboardStart")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.width < -40, model.onboardingPage < 2 {
                withAnimation(.easeOut(duration: 0.3)) { model.onboardingPage += 1 }
            } else if v.translation.width > 40, model.onboardingPage > 0 {
                withAnimation(.easeOut(duration: 0.3)) { model.onboardingPage -= 1 }
            }
        })
    }

    private func page(art: AnyView, kicker: String, title: String, text: String) -> some View {
        VStack(spacing: 16) {
            Spacer(minLength: 10)
            art
                .frame(width: 300, height: 230)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
                .shadow(color: Theme.highDeep.opacity(0.2), radius: 14, y: 6)
            SmallCaps(text: kicker, color: Theme.ink.opacity(0.75))
            Text(title)
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
            Text(text)
                .font(Theme.body(15))
                .foregroundStyle(Theme.ink.opacity(0.85))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
            Spacer(minLength: 30)
        }
    }

    private func skyBox(_ tier: Int) -> some View {
        LinearGradient(colors: [Theme.sky(tier).0, Theme.sky(tier).1], startPoint: .top, endPoint: .bottom)
    }

    /// V 字の群れと、遠くの湖
    private var art1: some View {
        ZStack {
            skyBox(1)
            Ellipse().fill(Color(hex: 0x8FB7CF)).frame(width: 160, height: 34).offset(x: 70, y: 98)
            Rectangle().fill(Theme.ground(1).0).frame(height: 30).frame(maxHeight: .infinity, alignment: .bottom)
            let sp = Species.all[0]
            ForEach(0..<9, id: \.self) { i in
                let k = CGFloat((i + 1) / 2), side: CGFloat = i % 2 == 1 ? -1 : 1
                BirdArt(species: sp, flap: i % 2 == 0 ? 0.2 : 0.7, size: 34)
                    .offset(x: 40 - k * 26, y: -20 + side * k * 20)
            }
        }
    }

    /// 風の矢印で群れがななめに下がる
    private var art2: some View {
        ZStack {
            skyBox(2)
            Path { p in
                p.move(to: CGPoint(x: 30, y: 70)); p.addLine(to: CGPoint(x: 130, y: 70))
                p.addLine(to: CGPoint(x: 180, y: 120)); p.addLine(to: CGPoint(x: 280, y: 120))
            }
            .stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
            RoundedRectangle(cornerRadius: 10).fill(Theme.highDeep.opacity(0.22)).frame(width: 54, height: 54).offset(x: 5, y: -45)
            RoundedRectangle(cornerRadius: 10).stroke(Color.white, lineWidth: 1.5).frame(width: 54, height: 54).offset(x: 5, y: -45)
            WindGlyph(wind: .down, size: 46).offset(x: 5, y: -45)
            BirdArt(species: Species.all[1], flap: 0.2, size: 36).offset(x: -80, y: -45)
            BirdArt(species: Species.all[1], flap: 0.8, size: 36).offset(x: 90, y: 5)
            WindGlyph(wind: .up, size: 36).offset(x: -90, y: 70).opacity(0.8)
            WindGlyph(wind: .tail, size: 36).offset(x: 0, y: 70).opacity(0.8)
            WindGlyph(wind: .down, size: 36).offset(x: 90, y: 70).opacity(0.8)
        }
    }

    /// 雷雲と鷹
    private var art3: some View {
        ZStack {
            skyBox(5)
            CloudShape().fill(LinearGradient(colors: [Theme.storm, Theme.stormDeep], startPoint: .top, endPoint: .bottom))
                .frame(width: 130, height: 70).offset(x: -60, y: -40)
            BoltShape().fill(Theme.bolt).frame(width: 26, height: 42).offset(x: -60, y: -20)
            HawkShape().fill(Theme.hawk).frame(width: 80, height: 64).offset(x: 80, y: -50)
            RoundedRectangle(cornerRadius: 20).stroke(Theme.danger.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .frame(width: 140, height: 120).offset(x: 80, y: -30)
            ForEach(0..<4, id: \.self) { i in
                BirdArt(species: Species.all[2], flap: i % 2 == 0 ? 0.3 : 0.7, size: 32)
                    .offset(x: -40 + CGFloat(i) * 28, y: 60 + CGFloat(i % 2) * 12)
            }
        }
    }
}
