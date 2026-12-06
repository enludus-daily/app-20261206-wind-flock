import SwiftUI

/// 盤の大きさ：横 9 × 縦 7 のマスと、下の地上の帯
struct BoardGeo {
    let s: CGFloat
    let origin: CGPoint
    static let groundRatio: CGFloat = 0.8

    static func fitting(in size: CGSize) -> BoardGeo {
        let s = min(size.width / CGFloat(Sky.width), size.height / (CGFloat(Sky.height) + groundRatio))
        let w = s * CGFloat(Sky.width), h = s * (CGFloat(Sky.height) + groundRatio)
        return BoardGeo(s: s, origin: CGPoint(x: (size.width - w) / 2, y: (size.height - h) / 2))
    }

    var size: CGSize { CGSize(width: s * CGFloat(Sky.width), height: s * (CGFloat(Sky.height) + Self.groundRatio)) }
    var gridHeight: CGFloat { s * CGFloat(Sky.height) }

    func rect(_ c: Int) -> CGRect {
        CGRect(x: CGFloat(c % Sky.width) * s, y: CGFloat(c / Sky.width) * s, width: s, height: s)
    }

    func center(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: (CGFloat(x) + 0.5) * s, y: (CGFloat(y) + 0.5) * s)
    }

    func index(at p: CGPoint) -> Int? {
        let x = Int(floor(p.x / s)), y = Int(floor(p.y / s))
        guard x >= 0, x < Sky.width, y >= 0, y < Sky.height else { return nil }
        return y * Sky.width + x
    }
}

/// 遊ぶ盤：空・地形・風・鷹・迷い鳥・群れ。タップで風を置く
struct SkyBoard: View {
    @Environment(AppModel.self) private var model
    let geo: BoardGeo

    var body: some View {
        let sky = model.sky
        let flight = model.flight
        let tick = model.tick
        let past = flight.map { Array($0.ticks.prefix(tick + 1)).flatMap(\.events) } ?? []
        let goneHawks = Set(past.compactMap { e -> Int? in
            if case .hawk(let h, _, _) = e { return h }
            return nil
        })
        let picked = Set(past.compactMap { e -> Int? in
            if case .picked(let c, _) = e { return c }
            return nil
        })
        ZStack(alignment: .topLeading) {
            SkyBackdrop(sky: sky, geo: geo)
                .equatable()
            // 休み場の帯（右の端）
            restBand(sky)
            // 鷹のねらう範囲
            ForEach(sky.hawks, id: \.self) { h in
                hawk(h, gone: goneHawks.contains(h))
            }
            // 迷い鳥
            ForEach(model.strays.sorted(by: { $0.key < $1.key }), id: \.key) { cell, count in
                if !picked.contains(cell) { stray(cell, count: count) }
            }
            // はじめての区間：置く所を光らせる
            if case .tutorial = model.journey.kind, model.flight == nil, model.winds[12] != .down {
                RoundedRectangle(cornerRadius: geo.s * 0.22, style: .continuous)
                    .stroke(Theme.sun, lineWidth: 3)
                    .background(RoundedRectangle(cornerRadius: geo.s * 0.22, style: .continuous).fill(Theme.sunLight.opacity(0.35)))
                    .frame(width: geo.s - 4, height: geo.s - 4)
                    .position(geo.center(3, 1))
                    .allowsHitTesting(false)
            }
            // 置いた風
            ForEach(model.winds.sorted(by: { $0.key < $1.key }), id: \.key) { cell, wind in
                let r = geo.rect(cell)
                ZStack {
                    RoundedRectangle(cornerRadius: geo.s * 0.22, style: .continuous)
                        .fill(Theme.highDeep.opacity(0.22))
                    RoundedRectangle(cornerRadius: geo.s * 0.22, style: .continuous)
                        .stroke(Color.white.opacity(0.8), lineWidth: 1.5)
                    WindGlyph(wind: wind, size: geo.s * 0.82)
                }
                .frame(width: r.width - 4, height: r.height - 4)
                .position(x: r.midX, y: r.midY)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
                .allowsHitTesting(false)
            }
            // 入ってくる群れ（飛ぶ前）
            if flight == nil { entryMarks(sky) }
            // 群れ
            ForEach(model.currentBirds) { b in
                bird(b, flying: model.flying)
            }
            // 雷・鷹の一瞬
            if let f = model.flash, model.flying {
                BoltShape()
                    .fill(Theme.bolt)
                    .frame(width: geo.s * 0.5, height: geo.s * 0.7)
                    .position(x: geo.rect(f).midX, y: geo.rect(f).midY)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in
            if let i = geo.index(at: p) { model.tap(cell: i) }
        }
        .animation(model.still || model.uiTest ? nil : .spring(response: 0.28, dampingFraction: 0.7), value: model.winds)
    }

    private func restBand(_ sky: Sky) -> some View {
        let top = CGFloat(sky.restTop) * geo.s, h = CGFloat(sky.restBot - sky.restTop + 1) * geo.s
        return ZStack(alignment: .trailing) {
            LinearGradient(colors: [Theme.restLight.opacity(0), Theme.restLight.opacity(0.75)], startPoint: .leading, endPoint: .trailing)
            Capsule().fill(Theme.rest).frame(width: geo.s * 0.26)
                .overlay(Capsule().stroke(Color.white, lineWidth: 2))
                .overlay(Image(systemName: "flag.fill").font(.system(size: geo.s * 0.16, weight: .bold)).foregroundStyle(.white))
                .padding(.vertical, 4)
                .padding(.trailing, 3)
        }
        .frame(width: geo.s * 1.2, height: h)
        .offset(x: geo.size.width - geo.s * 1.2, y: top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func hawk(_ h: Int, gone: Bool) -> some View {
        let x = Double(h % Sky.width), y = Double(h / Sky.width)
        let area = CGRect(x: (x - 1) * geo.s, y: (y - 1) * geo.s, width: geo.s * 3, height: geo.s * 3)
        return ZStack {
            RoundedRectangle(cornerRadius: geo.s * 0.4, style: .continuous)
                .fill(Theme.danger.opacity(gone ? 0 : 0.08))
            RoundedRectangle(cornerRadius: geo.s * 0.4, style: .continuous)
                .stroke(Theme.danger.opacity(gone ? 0.15 : 0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            HawkShape()
                .fill(Theme.hawk)
                .overlay(HawkShape().stroke(Color(hex: 0x3B2817), lineWidth: 1))
                .frame(width: geo.s * 0.95, height: geo.s * 0.8)
                .opacity(gone ? 0 : 1)
                .offset(y: gone ? -geo.s * 2 : 0)
        }
        .frame(width: area.width, height: area.height)
        .position(x: area.midX, y: area.midY)
        .allowsHitTesting(false)
    }

    private func stray(_ cell: Int, count: Int) -> some View {
        let r = geo.rect(cell)
        return ZStack {
            Circle().fill(Theme.sunLight.opacity(0.55)).frame(width: geo.s * 0.86)
            Circle().stroke(Theme.sun, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).frame(width: geo.s * 0.86)
            BirdArt(species: model.journey.species, plumage: model.save.plumage, flap: 0.7, size: geo.s * 0.62)
            Text(verbatim: "\(count)")
                .font(Theme.number(11))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 4)
                .background(Capsule().fill(Theme.cloud))
                .offset(x: geo.s * 0.3, y: -geo.s * 0.3)
        }
        .position(x: r.midX, y: r.midY)
        .allowsHitTesting(false)
    }

    private func entryMarks(_ sky: Sky) -> some View {
        // 同じ段から入る群れは 1 つの札にまとめる
        var byRow: [Int: Int] = [:]
        for g in Formation.groups(pattern: sky.pattern, entry: sky.entry, birds: model.run.birds) { byRow[g.y, default: 0] += g.n }
        let rows = byRow.sorted { $0.key < $1.key }.map { (y: $0.key, n: $0.value) }
        return ForEach(rows, id: \.y) { g in
            HStack(spacing: 0) {
                BirdArt(species: model.journey.species, plumage: model.save.plumage, flap: 0.25, size: geo.s * 0.6)
                Text(verbatim: "×\(g.n)")
                    .font(Theme.number(13))
                    .foregroundStyle(Theme.ink)
            }
            .padding(.trailing, 5)
            .background(Capsule().fill(Theme.cloud.opacity(0.9)))
            .overlay(Capsule().stroke(Theme.sun, lineWidth: 1.5))
            .position(x: geo.s * 0.48, y: (CGFloat(g.y) + 0.5) * geo.s)
            .allowsHitTesting(false)
        }
    }

    private func bird(_ b: BirdSpot, flying: Bool) -> some View {
        // 群れの中の並び：先頭を前に、うしろへ左右交互
        let spacing = min(0.17, 0.75 / Double(max(1, (b.size + 1) / 2)))
        let k = Double((b.slot + 1) / 2)
        let side: Double = b.slot % 2 == 1 ? -1 : 1
        let dx = 0.16 - spacing * k
        let dy = side * spacing * 0.9 * k
        let x = Double(b.x) + dx + (b.gone ? 0.6 : 0)
        let y = Double(b.y) + dy
        let flap = flying ? Double((model.tick + b.id) % 2) : 0.35
        return BirdArt(species: model.journey.species, plumage: model.save.plumage, flap: flap, size: geo.s * 0.62)
            .opacity(b.gone ? 0 : 1)
            .position(geo.center(x, y))
            .allowsHitTesting(false)
    }
}

/// 空と地形（変わらないので、区間ごとに 1 回だけ描く）
struct SkyBackdrop: View, Equatable {
    let sky: Sky
    let geo: BoardGeo

    nonisolated static func == (a: SkyBackdrop, b: SkyBackdrop) -> Bool {
        a.sky.rows == b.sky.rows && a.sky.tier == b.sky.tier && a.sky.restTop == b.sky.restTop && a.geo.s == b.geo.s
    }

    var body: some View {
        Canvas { ctx, size in
            let s = geo.s
            let (top, bottom) = Theme.sky(sky.tier)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: geo.gridHeight)))
            // 遠くの薄い雲（飾り）
            var rng = SeededRandom(seed: UInt64(sky.tier * 31 + sky.entry * 7 + sky.restTop))
            for _ in 0..<4 {
                let w = s * CGFloat(1.6 + rng.double() * 1.8)
                let r = CGRect(x: CGFloat(rng.double()) * size.width - w / 3, y: CGFloat(rng.double()) * geo.gridHeight * 0.8, width: w, height: w * 0.42)
                ctx.fill(CloudShape().path(in: r), with: .color(.white.opacity(0.22)))
            }
            // マスの目印（小さな点）
            for y in 0..<Sky.height {
                for x in 0..<Sky.width {
                    let c = CGPoint(x: (CGFloat(x) + 0.5) * s, y: (CGFloat(y) + 0.5) * s)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 1.5, y: c.y - 1.5, width: 3, height: 3)), with: .color(.white.opacity(0.55)))
                }
            }
            // 上昇気流（下から上へゆらぐ線）
            for c in 0..<sky.cells where sky.isUpdraft(c) {
                let r = geo.rect(c)
                ctx.fill(Path(roundedRect: r.insetBy(dx: 3, dy: 3), cornerRadius: s * 0.2), with: .color(Theme.sunLight.opacity(0.3)))
                for k in 0..<3 {
                    var p = Path()
                    let x = r.minX + r.width * (0.28 + 0.22 * CGFloat(k))
                    p.move(to: CGPoint(x: x, y: r.maxY - 5))
                    p.addCurve(to: CGPoint(x: x, y: r.minY + 6), control1: CGPoint(x: x - 6, y: r.midY + 4), control2: CGPoint(x: x + 6, y: r.midY - 4))
                    ctx.stroke(p, with: .color(Theme.sunDeep.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
                var head = Path()
                head.move(to: CGPoint(x: r.midX - 5, y: r.minY + 11))
                head.addLine(to: CGPoint(x: r.midX, y: r.minY + 5))
                head.addLine(to: CGPoint(x: r.midX + 5, y: r.minY + 11))
                ctx.stroke(head, with: .color(Theme.sunDeep), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            // 山（列ごとに峰）
            for x in 0..<Sky.width {
                let cells = (0..<Sky.height).filter { sky.isMountain($0 * Sky.width + x) }
                guard let topY = cells.min() else { continue }
                let left = CGFloat(x) * s, right = left + s
                let peak = CGFloat(topY) * s
                var p = Path()
                p.move(to: CGPoint(x: left - s * 0.55, y: geo.gridHeight + 1))
                p.addQuadCurve(to: CGPoint(x: left + s * 0.5, y: peak + s * 0.04), control: CGPoint(x: left - s * 0.05, y: peak + s * 0.55))
                p.addQuadCurve(to: CGPoint(x: right + s * 0.55, y: geo.gridHeight + 1), control: CGPoint(x: right + s * 0.05, y: peak + s * 0.55))
                p.closeSubpath()
                ctx.fill(p, with: .linearGradient(Gradient(colors: [Theme.mountain, Theme.mountainDeep]), startPoint: CGPoint(x: 0, y: peak), endPoint: CGPoint(x: 0, y: geo.gridHeight)))
                // 日の当たらない側
                var shade = Path()
                shade.move(to: CGPoint(x: left + s * 0.5, y: peak + s * 0.04))
                shade.addQuadCurve(to: CGPoint(x: right + s * 0.55, y: geo.gridHeight + 1), control: CGPoint(x: right + s * 0.05, y: peak + s * 0.55))
                shade.addLine(to: CGPoint(x: left + s * 0.62, y: geo.gridHeight + 1))
                shade.closeSubpath()
                ctx.fill(shade, with: .color(Theme.mountainDeep.opacity(0.45)))
                var snow = Path()
                snow.move(to: CGPoint(x: left + s * 0.24, y: peak + s * 0.26))
                snow.addLine(to: CGPoint(x: left + s * 0.5, y: peak + s * 0.04))
                snow.addLine(to: CGPoint(x: right - s * 0.24, y: peak + s * 0.26))
                snow.addLine(to: CGPoint(x: left + s * 0.6, y: peak + s * 0.32))
                snow.addLine(to: CGPoint(x: left + s * 0.45, y: peak + s * 0.24))
                snow.closeSubpath()
                ctx.fill(snow, with: .color(Theme.snow))
            }
            // 雷雲
            for c in 0..<sky.cells where sky.isCloud(c) {
                let r = geo.rect(c).insetBy(dx: -s * 0.12, dy: s * 0.02)
                ctx.fill(CloudShape().path(in: r.offsetBy(dx: 0, dy: 2)), with: .color(Theme.stormDeep.opacity(0.5)))
                ctx.fill(CloudShape().path(in: r), with: .linearGradient(Gradient(colors: [Theme.storm, Theme.stormDeep]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
                let b = CGRect(x: r.midX - s * 0.12, y: r.midY + s * 0.02, width: s * 0.24, height: s * 0.4)
                ctx.fill(BoltShape().path(in: b), with: .color(Theme.bolt))
            }
            // 地上の帯
            let g = CGRect(x: 0, y: geo.gridHeight, width: size.width, height: size.height - geo.gridHeight)
            let (near, far) = Theme.ground(sky.tier)
            ctx.fill(Path(g), with: .color(far))
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: g.minY + g.height * 0.45))
            var hx: CGFloat = 0
            var k = 0
            while hx < size.width {
                hill.addQuadCurve(to: CGPoint(x: hx + s * 1.5, y: g.minY + g.height * (k % 2 == 0 ? 0.4 : 0.5)), control: CGPoint(x: hx + s * 0.75, y: g.minY + g.height * 0.15))
                hx += s * 1.5
                k += 1
            }
            hill.addLine(to: CGPoint(x: size.width, y: size.height))
            hill.addLine(to: CGPoint(x: 0, y: size.height))
            hill.closeSubpath()
            ctx.fill(hill, with: .color(near))
            // 区間ごとの地上の印（湿地の葦・田んぼの畔・川・海の白波・湖）
            switch sky.tier {
            case 0, 6:
                let lake = CGRect(x: size.width * 0.55, y: g.minY + g.height * 0.5, width: size.width * 0.5, height: g.height * 0.4)
                ctx.fill(Path(ellipseIn: lake), with: .color(Color(hex: 0x8FB7CF).opacity(0.9)))
                for i in 0..<6 {
                    let x = size.width * (0.08 + 0.07 * CGFloat(i))
                    ctx.stroke(ReedShape().path(in: CGRect(x: x, y: g.minY + g.height * 0.3, width: s * 0.5, height: g.height * 0.6)), with: .color(Color(hex: 0x3F5A45)), lineWidth: 1.5)
                }
            case 2:
                var x: CGFloat = s * 0.3
                while x < size.width {
                    ctx.stroke(Path(CGRect(x: x, y: g.minY + g.height * 0.55, width: s * 1.1, height: g.height * 0.3)), with: .color(Color(hex: 0x6F8F3E)), lineWidth: 1.2)
                    x += s * 1.4
                }
            case 3:
                var river = Path()
                river.move(to: CGPoint(x: 0, y: g.minY + g.height * 0.7))
                river.addCurve(to: CGPoint(x: size.width, y: g.minY + g.height * 0.6), control1: CGPoint(x: size.width * 0.3, y: g.minY + g.height * 0.4), control2: CGPoint(x: size.width * 0.6, y: g.minY + g.height * 0.95))
                ctx.stroke(river, with: .color(Color(hex: 0x86BCDD)), lineWidth: s * 0.22)
            case 5:
                ctx.fill(Path(CGRect(x: size.width * 0.45, y: g.minY + g.height * 0.45, width: size.width * 0.55, height: g.height * 0.55)), with: .color(Color(hex: 0x4F7FA8)))
                for i in 0..<5 {
                    let x = size.width * (0.5 + 0.1 * CGFloat(i))
                    var wave = Path()
                    wave.move(to: CGPoint(x: x, y: g.minY + g.height * 0.7))
                    wave.addQuadCurve(to: CGPoint(x: x + s * 0.5, y: g.minY + g.height * 0.7), control: CGPoint(x: x + s * 0.25, y: g.minY + g.height * 0.55))
                    ctx.stroke(wave, with: .color(.white.opacity(0.8)), lineWidth: 1.5)
                }
            default:
                break
            }
        }
        .frame(width: geo.size.width, height: geo.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
