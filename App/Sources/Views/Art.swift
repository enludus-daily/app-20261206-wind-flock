import SwiftUI

/// 飛んでいる鳥を横から（右向き）。flap 0 は翼が上、1 は下。間はなめらかにつながる
struct BirdShape: Shape {
    var flap: Double
    var span: Double = 1

    var animatableData: Double {
        get { flap }
        set { flap = newValue }
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        let cx = r.midX, cy = r.midY + h * 0.06
        // 体（右が頭。細長い紡錘形）
        p.move(to: CGPoint(x: cx - w * 0.30, y: cy))
        p.addQuadCurve(to: CGPoint(x: cx + w * 0.18, y: cy - h * 0.06), control: CGPoint(x: cx - w * 0.02, y: cy - h * 0.13))
        p.addQuadCurve(to: CGPoint(x: cx - w * 0.30, y: cy), control: CGPoint(x: cx - w * 0.02, y: cy + h * 0.12))
        // 首と頭とくちばし
        p.addEllipse(in: CGRect(x: cx + w * 0.13, y: cy - h * 0.13, width: w * 0.14, height: h * 0.12))
        p.move(to: CGPoint(x: cx + w * 0.26, y: cy - h * 0.09))
        p.addLine(to: CGPoint(x: cx + w * 0.40, y: cy - h * 0.06))
        p.addLine(to: CGPoint(x: cx + w * 0.26, y: cy - h * 0.04))
        p.closeSubpath()
        // 尾（扇）
        p.move(to: CGPoint(x: cx - w * 0.26, y: cy - h * 0.01))
        p.addLine(to: CGPoint(x: cx - w * 0.45, y: cy - h * 0.08))
        p.addLine(to: CGPoint(x: cx - w * 0.43, y: cy + h * 0.07))
        p.closeSubpath()
        // 翼：肩から長く後ろへ。flap 0 で上、1 で下。先が細くとがる
        let reach = 0.48 * min(1.25, span)
        let tip = CGPoint(x: cx - w * 0.20 * span, y: cy + h * (-reach + (reach + 0.30) * flap))
        let lift = h * (-0.12 + 0.2 * flap)
        p.move(to: CGPoint(x: cx + w * 0.10, y: cy - h * 0.03))
        p.addQuadCurve(to: tip, control: CGPoint(x: cx + w * 0.06, y: (cy + tip.y) / 2 + lift))
        p.addQuadCurve(to: CGPoint(x: cx - w * 0.14, y: cy), control: CGPoint(x: cx - w * 0.10, y: (cy + tip.y) / 2))
        p.closeSubpath()
        return p
    }
}

/// 腹の白い線
struct BellyLine: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let cy = r.midY + r.height * 0.06
        p.move(to: CGPoint(x: r.midX - r.width * 0.22, y: cy + r.height * 0.03))
        p.addQuadCurve(to: CGPoint(x: r.midX + r.width * 0.14, y: cy - r.height * 0.01), control: CGPoint(x: r.midX - r.width * 0.02, y: cy + r.height * 0.09))
        return p
    }
}

/// 1 羽の鳥（種類と羽の色）
struct BirdArt: View {
    let species: Species
    var plumage = 0
    var flap: Double = 0.3
    var size: CGFloat = 24

    var body: some View {
        let tint = Plumage.all[min(plumage, Plumage.all.count - 1)].tint
        let bodyColor = tint == 0 ? Color(hex: species.body) : Color(hex: tint)
        ZStack {
            BirdShape(flap: flap, span: species.span)
                .fill(bodyColor)
            BirdShape(flap: flap, span: species.span)
                .stroke(Color(hex: species.tip).opacity(0.85), lineWidth: max(0.8, size * 0.04))
            BellyLine()
                .stroke(Color(hex: species.belly), style: StrokeStyle(lineWidth: max(1.2, size * 0.06), lineCap: .round))
        }
        .frame(width: size, height: size)
    }
}

/// やわらかい雲（丸を重ねる）
struct CloudShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.addRoundedRect(in: CGRect(x: r.minX + w * 0.05, y: r.minY + h * 0.45, width: w * 0.9, height: h * 0.45), cornerSize: CGSize(width: h * 0.22, height: h * 0.22))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.12, y: r.minY + h * 0.25, width: w * 0.4, height: h * 0.55))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.36, y: r.minY + h * 0.08, width: w * 0.42, height: h * 0.66))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.6, y: r.minY + h * 0.32, width: w * 0.3, height: h * 0.45))
        return p
    }
}

/// 稲妻
struct BoltShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.55, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.2, y: r.minY + r.height * 0.55))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.48, y: r.minY + r.height * 0.55))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.32, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.82, y: r.minY + r.height * 0.4))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.55, y: r.minY + r.height * 0.4))
        p.closeSubpath()
        return p
    }
}

/// 鷹（翼を大きく広げて輪を描く姿を下から）。指のように分かれた翼の先と扇の尾
struct HawkShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let cx = r.midX, cy = r.midY, w = r.width, h = r.height
        // 頭
        p.addEllipse(in: CGRect(x: cx - w * 0.06, y: cy - h * 0.40, width: w * 0.12, height: h * 0.16))
        // 体
        p.addEllipse(in: CGRect(x: cx - w * 0.08, y: cy - h * 0.28, width: w * 0.16, height: h * 0.52))
        // 尾（扇）
        p.move(to: CGPoint(x: cx - w * 0.05, y: cy + h * 0.18))
        p.addLine(to: CGPoint(x: cx - w * 0.13, y: cy + h * 0.46))
        p.addQuadCurve(to: CGPoint(x: cx + w * 0.13, y: cy + h * 0.46), control: CGPoint(x: cx, y: cy + h * 0.54))
        p.addLine(to: CGPoint(x: cx + w * 0.05, y: cy + h * 0.18))
        p.closeSubpath()
        // 翼（左右）。前の縁は少し上がり、先は指のように 3 本
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            p.move(to: CGPoint(x: cx + sx * w * 0.06, y: cy - h * 0.16))
            p.addQuadCurve(to: CGPoint(x: cx + sx * w * 0.42, y: cy - h * 0.20), control: CGPoint(x: cx + sx * w * 0.24, y: cy - h * 0.30))
            p.addLine(to: CGPoint(x: cx + sx * w * 0.50, y: cy - h * 0.14))
            p.addLine(to: CGPoint(x: cx + sx * w * 0.42, y: cy - h * 0.10))
            p.addLine(to: CGPoint(x: cx + sx * w * 0.49, y: cy - h * 0.04))
            p.addLine(to: CGPoint(x: cx + sx * w * 0.40, y: cy - h * 0.02))
            p.addLine(to: CGPoint(x: cx + sx * w * 0.45, y: cy + h * 0.06))
            p.addQuadCurve(to: CGPoint(x: cx + sx * w * 0.06, y: cy + h * 0.10), control: CGPoint(x: cx + sx * w * 0.24, y: cy + h * 0.14))
            p.closeSubpath()
        }
        return p
    }
}

/// 風の流線の矢印（白）。上・下・追い風
struct WindGlyph: View {
    let wind: Wind
    var size: CGFloat
    var color: Color = Theme.wind

    var body: some View {
        Canvas { ctx, sz in
            let s = min(sz.width, sz.height)
            let o = CGPoint(x: (sz.width - s) / 2, y: (sz.height - s) / 2)
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * s, y: o.y + y * s) }
            let style = StrokeStyle(lineWidth: max(2.5, s * 0.11), lineCap: .round, lineJoin: .round)
            switch wind {
            case .up, .down:
                let up = wind == .up
                let (y0, y1): (CGFloat, CGFloat) = up ? (0.78, 0.22) : (0.22, 0.78)
                for (k, dx) in [CGFloat(-0.16), 0.12].enumerated() {
                    var line = Path()
                    line.move(to: pt(0.22 + dx, y0))
                    line.addCurve(to: pt(0.62 + dx, y1), control1: pt(0.42 + dx, y0), control2: pt(0.42 + dx, y1))
                    ctx.stroke(line, with: .color(color.opacity(k == 0 ? 0.55 : 1)), style: style)
                }
                var head = Path()
                let tip = pt(0.74, y1)
                head.move(to: CGPoint(x: tip.x - s * 0.2, y: tip.y))
                head.addLine(to: tip)
                head.addLine(to: CGPoint(x: tip.x, y: tip.y + (up ? s * 0.2 : -s * 0.2)))
                ctx.stroke(head, with: .color(color), style: style)
            case .tail:
                for (k, y) in [CGFloat(0.36), 0.64].enumerated() {
                    var line = Path()
                    line.move(to: pt(0.12, y))
                    line.addCurve(to: pt(0.62, y), control1: pt(0.3, y - 0.08), control2: pt(0.45, y + 0.08))
                    ctx.stroke(line, with: .color(color.opacity(k == 0 ? 1 : 0.6)), style: style)
                }
                for dx in [CGFloat(0.0), 0.16] {
                    var head = Path()
                    head.move(to: pt(0.6 + dx, 0.32))
                    head.addLine(to: pt(0.74 + dx, 0.5))
                    head.addLine(to: pt(0.6 + dx, 0.68))
                    ctx.stroke(head, with: .color(color), style: style)
                }
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
}

/// 葦と水（休み場の印）
struct ReedShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        for (i, x) in [0.2, 0.42, 0.62, 0.8].enumerated() {
            let top = r.minY + r.height * (i % 2 == 0 ? 0.1 : 0.28)
            p.move(to: CGPoint(x: r.minX + r.width * x, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.minX + r.width * (x + 0.06), y: top), control: CGPoint(x: r.minX + r.width * (x - 0.04), y: r.midY))
        }
        return p
    }
}
