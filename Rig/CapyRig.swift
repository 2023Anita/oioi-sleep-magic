import SwiftUI

// MARK: - Mesh-warp rig
//
// The watercolor poses are single pictures, so joints are faked the Live2D way: the picture
// is cut into a grid of triangles, every grid point is moved by a few soft "deformers"
// (rotate an arm around its shoulder, swing the hat tip, lift the blanket), and each triangle
// is drawn with its own affine transform. Deformers fade out with distance, so the picture
// bends instead of breaking, and each one runs a little behind the body (follow-through).

struct Deformer {
    var c: CGPoint            // centre of influence, in 0…1 of the picture
    var r: Double             // radius of influence (0…1)
    var pivot: CGPoint = .zero
    var angle: Double = 0     // radians
    var dx: Double = 0
    var dy: Double = 0

    static func joint(_ c: (Double, Double), _ r: Double, pivot p: (Double, Double), deg: Double) -> Deformer {
        Deformer(c: CGPoint(x: c.0, y: c.1), r: r, pivot: CGPoint(x: p.0, y: p.1), angle: deg * .pi / 180)
    }

    static func shift(_ c: (Double, Double), _ r: Double, dx: Double = 0, dy: Double = 0) -> Deformer {
        Deformer(c: CGPoint(x: c.0, y: c.1), r: r, dx: dx, dy: dy)
    }
}

struct RigFrame {
    var pose: CapyPose
    /// Draw this picture instead of the pose's own (the eyes-closed blink twin).
    var image: String? = nil
    var alpha: Double = 1
    var defs: [Deformer] = []
    var sx: Double = 1
    var sy: Double = 1
    var rot: Double = 0       // radians, around the feet
    var tx: Double = 0        // in units of the drawn height
    var ty: Double = 0
    var size: Double = 1
}

enum Rig {
    static let grid = 10

    static func warp(_ u: Double, _ v: Double, _ defs: [Deformer], aspect: Double) -> (Double, Double) {
        var du = 0.0, dv = 0.0
        for q in defs {
            let ru = u - q.c.x, rv = v - q.c.y
            let w = exp(-(ru * ru + rv * rv) / (q.r * q.r))
            if q.angle != 0 {
                let a = q.angle * w
                let pu = u - q.pivot.x, pv = (v - q.pivot.y) * aspect
                let cs = cos(a), sn = sin(a)
                du += (pu * cs - pv * sn) - pu
                dv += ((pu * sn + pv * cs) - pv) / aspect
            }
            du += q.dx * w
            dv += q.dy * w
        }
        return (u + du, v + dv)
    }

    /// Affine map taking source triangle s to destination triangle d.
    static func affine(_ s: [CGPoint], _ d: [CGPoint]) -> CGAffineTransform? {
        let x0 = s[0].x, y0 = s[0].y, x1 = s[1].x, y1 = s[1].y, x2 = s[2].x, y2 = s[2].y
        let det = x0 * (y1 - y2) - y0 * (x1 - x2) + (x1 * y2 - x2 * y1)
        guard abs(det) > 1e-9 else { return nil }
        func co(_ v0: CGFloat, _ v1: CGFloat, _ v2: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
            ((v0 * (y1 - y2) - y0 * (v1 - v2) + (v1 * y2 - v2 * y1)) / det,
             (x0 * (v1 - v2) - v0 * (x1 - x2) + (x1 * v2 - x2 * v1)) / det,
             (x0 * (y1 * v2 - y2 * v1) - y0 * (x1 * v2 - x2 * v1) + v0 * (x1 * y2 - x2 * y1)) / det)
        }
        let (a, c, e) = co(d[0].x, d[1].x, d[2].x)
        let (b, dd, f) = co(d[0].y, d[1].y, d[2].y)
        return CGAffineTransform(a: a, b: b, c: c, d: dd, tx: e, ty: f)
    }

    /// Draws one rig frame. The picture stands on the bottom centre of `size`; `height` is its
    /// drawn height before `size` scaling. Returns the mapper so effects can follow a body part.
    @discardableResult
    static func draw(_ f: RigFrame, in ctx: GraphicsContext, size: CGSize, height: CGFloat) -> ((Double, Double) -> CGPoint)? {
        guard f.alpha > 0.01 else { return nil }
        let img = ctx.resolve(Image(f.image ?? f.pose.imageName))
        let iw = img.size.width, ih = img.size.height
        guard iw > 0, ih > 0 else { return nil }
        let dh = Double(height) * f.size
        let dw = dh * Double(iw / ih)
        let aspect = Double(ih / iw)
        let bx = Double(size.width) / 2 + f.tx * dh
        let by = Double(size.height) - Double(size.height) * 0.03 + f.ty * dh
        let cr = cos(f.rot), sr = sin(f.rot)

        let map: (Double, Double) -> CGPoint = { u, v in
            let (a, b) = warp(u, v, f.defs, aspect: aspect)
            let X = (a - 0.5) * dw * f.sx, Y = (b - 1) * dh * f.sy
            return CGPoint(x: bx + X * cr - Y * sr, y: by + X * sr + Y * cr)
        }

        let n = grid
        var pts = [[CGPoint]](repeating: [], count: n + 1)
        for j in 0...n { for i in 0...n { pts[j].append(map(Double(i) / Double(n), Double(j) / Double(n))) } }

        var layer = ctx
        layer.opacity = f.alpha
        let rect = CGRect(origin: .zero, size: img.size)
        for j in 0..<n {
            for i in 0..<n {
                let s = [CGPoint(x: CGFloat(i) / CGFloat(n) * iw, y: CGFloat(j) / CGFloat(n) * ih),
                         CGPoint(x: CGFloat(i + 1) / CGFloat(n) * iw, y: CGFloat(j) / CGFloat(n) * ih),
                         CGPoint(x: CGFloat(i + 1) / CGFloat(n) * iw, y: CGFloat(j + 1) / CGFloat(n) * ih),
                         CGPoint(x: CGFloat(i) / CGFloat(n) * iw, y: CGFloat(j + 1) / CGFloat(n) * ih)]
                let d = [pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i]]
                for tri in [[0, 1, 2], [0, 2, 3]] {
                    let ds = tri.map { d[$0] }, ss = tri.map { s[$0] }
                    guard let m = affine(ss, ds) else { continue }
                    // Grow each triangle by ~0.6 pt so neighbours overlap and no seam shows.
                    let cx = (ds[0].x + ds[1].x + ds[2].x) / 3, cy = (ds[0].y + ds[1].y + ds[2].y) / 3
                    var path = Path()
                    for (k, p) in ds.enumerated() {
                        let L = max(0.001, hypot(p.x - cx, p.y - cy))
                        let q = CGPoint(x: p.x + (p.x - cx) / L * 0.6, y: p.y + (p.y - cy) / L * 0.6)
                        if k == 0 { path.move(to: q) } else { path.addLine(to: q) }
                    }
                    path.closeSubpath()
                    var t = layer
                    t.clip(to: path)
                    t.concatenate(m)
                    t.draw(img, in: rect)
                }
            }
        }
        return map
    }
}

// MARK: - Easing

enum Ease {
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func smooth(_ x: Double) -> Double { let t = clamp(x); return t * t * (3 - 2 * t) }
    static func inOut(_ x: Double) -> Double {
        let t = clamp(x)
        return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }
    /// Damped wiggle that starts at 0 (a settle after an impulse).
    static func wiggle(_ x: Double, k: Double = 3, w: Double = 7) -> Double {
        x < 0 ? 0 : exp(-k * x) * sin(w * x)
    }
    static let tau = Double.pi * 2
}

// MARK: - Pose motion

/// The moving parts of each pose, measured on the art (0…1 of the picture).
enum PoseMotion {
    /// Breathing, head and hat follow-through, blink: the resting loop of a pose.
    static func idle(_ pose: CapyPose, t: Double, energy: Double = 1) -> RigFrame {
        let breath = sin(Ease.tau * 0.45 * t)
        let head = sin(Ease.tau * 0.25 * t)
        var f = RigFrame(pose: pose)
        switch pose {
        case .cheer:
            return cheer(t: t, amp: energy)
        case .lantern:
            return lantern(t: t, startle: 0)
        case .tuck, .sleep:
            let b = sin(Ease.tau * 0.5 * t)
            f.defs = [.shift((0.6, 0.72), 0.35, dy: -0.014 * b),
                      .joint((0.33, 0.3), 0.22, pivot: (0.42, 0.5), deg: 2 * sin(Ease.tau * 0.5 * t - 0.9))]
            f.sy = 1 + 0.012 * b
            f.sx = 1 - 0.006 * b
            return f
        case .yawn:
            f.defs = [.joint((0.42, 0.3), 0.3, pivot: (0.45, 0.6), deg: -3 + 1.2 * sin(t * 3.5)),
                      .shift((0.15, 0.36), 0.12, dx: 0.01 * sin(t * 11), dy: 0.008 * cos(t * 11)),
                      .joint((0.8, 0.2), 0.18, pivot: (0.65, 0.25), deg: 5 * sin(t * 3 - 1))]
        case .wave:
            f.defs = [.joint((0.4, 0.3), 0.3, pivot: (0.45, 0.62), deg: 2.5 * head + 3),
                      .joint((0.78, 0.25), 0.16, pivot: (0.6, 0.2), deg: 7 * sin(Ease.tau * 0.25 * t - 1.3)),
                      .joint((0.92, 0.43), 0.2, pivot: (0.78, 0.64), deg: 15 * sin(Ease.tau * 1.5 * t))]
        case .idle, .tilt, .read, .sunbathe, .walk, .suitcase:
            f.defs = [.joint((0.4, 0.3), 0.3, pivot: (0.45, 0.62), deg: 2.5 * head * energy),
                      .joint((0.78, 0.25), 0.16, pivot: (0.6, 0.2), deg: 7 * sin(Ease.tau * 0.25 * t - 1.3) * energy),
                      .shift((0.55, 0.72), 0.3, dx: 0.004 * breath)]
        case .stretch, .wake, .tired:
            f.defs = [.joint((0.45, 0.3), 0.3, pivot: (0.45, 0.62), deg: 2 * head * energy),
                      .joint((0.75, 0.15), 0.18, pivot: (0.6, 0.2), deg: 5 * sin(Ease.tau * 0.25 * t - 1.3) * energy)]
        }
        f.sy = 1 + 0.02 * breath
        f.sx = 1 - 0.008 * breath
        return f
    }

    /// The happy bounce: soft continuous hops, arms, hat and feet a beat behind the body.
    static func cheer(t: Double, amp a: Double) -> RigFrame {
        let period = 0.9
        let p = (t.truncatingRemainder(dividingBy: period)) / period
        let ph = Ease.tau * p
        let h = (1 - cos(ph)) / 2
        let land = pow(1 - h, 4)
        let vel = sin(ph)
        let sy = 1 + 0.035 * abs(vel) * (1 - land) - 0.07 * land * a
        var f = RigFrame(pose: .cheer)
        f.defs = [.joint((0.15, 0.27), 0.22, pivot: (0.33, 0.5), deg: 11 * a * sin(ph - 0.9)),
                  .joint((0.88, 0.33), 0.22, pivot: (0.7, 0.5), deg: -11 * a * sin(ph - 1.3)),
                  .joint((0.76, 0.2), 0.18, pivot: (0.6, 0.26), deg: 7 * a * sin(ph - 2.0)),
                  .joint((0.5, 0.33), 0.28, pivot: (0.5, 0.58), deg: 2.5 * sin(ph * 0.5 - 0.6)),
                  .joint((0.15, 0.86), 0.16, pivot: (0.32, 0.7), deg: 7 * a * sin(ph - 0.5)),
                  .joint((0.8, 0.95), 0.14, pivot: (0.66, 0.72), deg: -6 * a * sin(ph - 0.5))]
        f.ty = -0.14 * h * a
        f.sy = sy
        f.sx = 1 / pow(sy, 0.6)
        f.rot = 1.8 * .pi / 180 * sin(ph * 0.5 - 0.3)
        return f
    }

    /// Holding the lantern: the body sways, the lantern swings later and further.
    static func lantern(t: Double, startle: Double) -> RigFrame {
        let sw = sin(Ease.tau * 0.35 * t)
        var f = RigFrame(pose: .lantern)
        f.defs = [.joint((0.13, 0.7), 0.2, pivot: (0.37, 0.56), deg: 8 * sin(Ease.tau * 0.35 * t - 1.1) + 9 * startle),
                  .joint((0.66, 0.1), 0.18, pivot: (0.5, 0.2), deg: 6 * sin(Ease.tau * 0.35 * t - 1.6)),
                  .joint((0.36, 0.3), 0.26, pivot: (0.45, 0.58), deg: 2 * sin(Ease.tau * 0.35 * t - 0.6) + 3.5 * startle),
                  .shift((0.55, 0.75), 0.3, dx: 0.004 * sin(Ease.tau * 0.5 * t)),
                  .joint((0.3, 0.95), 0.14, pivot: (0.38, 0.75), deg: 5 * sw),
                  .joint((0.75, 0.95), 0.14, pivot: (0.62, 0.75), deg: -5 * sw)]
        f.rot = 2 * .pi / 180 * sw
        f.ty = -0.05 * abs(startle)
        f.sy = 1 + 0.012 * sin(Ease.tau * 0.5 * t)
        return f
    }

    /// Waking up: a stretch impulse and a slow lean back while rubbing an eye.
    static func yawn(k: Double) -> RigFrame {
        let st = 0.05 * Ease.wiggle(k)
        var f = RigFrame(pose: .yawn)
        f.defs = [.joint((0.42, 0.3), 0.3, pivot: (0.45, 0.6), deg: -5 * Ease.inOut(k / 0.9) + 1.2 * sin(k * 3.5)),
                  .shift((0.15, 0.36), 0.12, dx: 0.01 * sin(k * 11), dy: 0.008 * cos(k * 11)),
                  .joint((0.8, 0.2), 0.18, pivot: (0.65, 0.25), deg: 5 * sin(k * 6 - 1))]
        f.sy = 1 + st
        f.sx = 1 - st * 0.5
        f.rot = 1.2 * .pi / 180 * sin(k * 3)
        return f
    }
}

/// Pose blending: a frame fades in over `fade` seconds after `start` and out before `end`.
func blend(_ t: Double, start: Double, end: Double = .infinity, fadeIn: Double = 0.4, fadeOut: Double = 0.4) -> Double {
    Ease.smooth((t - start) / fadeIn) * (1 - Ease.smooth((t - end + fadeOut) / fadeOut))
}

// MARK: - Scripts

/// What the capybara does over time. `t` is seconds since the scene started.
enum CapyScript: Equatable {
    /// Morning card: asleep under the quilt → yawns awake → its pose for last night
    /// (a bouncing cheer after a good night).
    case morning(final: CapyPose, celebrate: Bool)
    /// Just living: breathing, blinking, hat and head following.
    case loop(CapyPose)
    /// Bedtime page: swinging the lantern; after `goToBed` it yawns and tucks in.
    case bedtime(goToBed: Double?)

    func frames(_ t: Double) -> [RigFrame] {
        switch self {
        case let .morning(final, celebrate):
            let t1 = 1.2, t2 = 2.4
            var out: [RigFrame] = []
            if t < t1 + 0.4 {
                var f = PoseMotion.idle(.tuck, t: t)
                f.alpha = 1 - Ease.smooth((t - t1) / 0.4)
                f.sy += 0.05 * Ease.wiggle(t - t1)
                out.append(f)
            }
            if t >= t1 && t < t2 + 0.2 {
                let k = t - t1
                var f = PoseMotion.yawn(k: k)
                let crouch = Ease.inOut((t - (t2 - 0.35)) / 0.45) * (1 - Ease.inOut((t - t2) / 0.4))
                f.sy -= 0.07 * crouch
                f.sx += 0.04 * crouch
                f.alpha = Ease.smooth(k / 0.4) * (1 - Ease.smooth((t - t2 + 0.15) / 0.35))
                out.append(f)
            }
            if t >= t2 - 0.15 {
                let k = max(0, t - t2)
                var f = celebrate ? PoseMotion.cheer(t: k, amp: Ease.smooth(k / 0.5)) : PoseMotion.idle(final, t: k)
                if !celebrate { f.sy += 0.04 * Ease.wiggle(k) }
                f.alpha = Ease.smooth((t - t2 + 0.15) / 0.35)
                out.append(f)
            }
            return out
        case let .loop(pose):
            let blinkable = pose.blinkImageName != nil
            let f = PoseMotion.idle(pose, t: t)
            guard blinkable else { return [f] }
            // A soft 0.18 s blink every 2.7 s.
            let bp = t.truncatingRemainder(dividingBy: 2.7)
            let b = max(0, 1 - abs(bp - 2.6) / 0.09)
            var closed = f
            closed.image = pose.blinkImageName
            closed.alpha = b      // drawn over the open eyes, so the body never thins out
            return [f, closed]
        case let .bedtime(goToBed):
            guard let g = goToBed, t >= g else {
                return [PoseMotion.lantern(t: t, startle: Ease.wiggle(t - 0.15, k: 2.5, w: 6))]
            }
            let k = t - g
            var out: [RigFrame] = []
            if k < 0.4 {
                var f = PoseMotion.lantern(t: t, startle: 0)
                f.alpha = 1 - Ease.smooth(k / 0.4)
                out.append(f)
            }
            if k < 1.5 {
                var f = PoseMotion.yawn(k: k)
                f.size = 0.92
                f.alpha = Ease.smooth(k / 0.4) * (1 - Ease.smooth((k - 1.1) / 0.4))
                out.append(f)
            }
            if k >= 1.1 {
                let s = k - 1.1
                var f = PoseMotion.idle(.tuck, t: s)
                let settle = 0.07 * exp(-3.5 * s) * cos(8 * s)
                f.sy -= settle
                f.sx += settle * 0.6
                f.size = 1.05
                f.alpha = Ease.smooth(s / 0.4)
                out.append(f)
            }
            return out
        }
    }
}

/// Canvas + timeline that plays a script. Pauses in always-on (wrist down) and when hidden.
struct CapyRigView: View {
    var script: CapyScript
    var start: Date
    var height: CGFloat
    var fx: Bool = true

    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: dimmed || reduceMotion)) { tl in
            let t = (dimmed || reduceMotion) ? 30 : tl.date.timeIntervalSince(start)
            Canvas { ctx, size in
                let frames = script.frames(max(0, t))
                if fx { CapyEffects.behind(frames, t: t, ctx: ctx, size: size) }
                for f in frames {
                    let map = Rig.draw(f, in: ctx, size: size, height: height)
                    if fx, f.pose == .lantern, let map { CapyEffects.lanternGlow(map, alpha: f.alpha, t: t, ctx: ctx) }
                }
                if fx { CapyEffects.front(frames, t: t, ctx: ctx, size: size) }
            }
        }
        .accessibilityHidden(true)
    }
}

enum CapyEffects {
    static func behind(_ frames: [RigFrame], t: Double, ctx: GraphicsContext, size: CGSize) {
        guard let cheer = frames.first(where: { $0.pose == .cheer }), cheer.alpha > 0.05 else { return }
        var g = ctx
        g.addFilter(.shadow(color: Color(hex: 0xFFDC8C, opacity: 0.8), radius: 3))
        for i in 0..<10 {
            let fi = Double(i)
            let a = fi * 0.9 + t * 0.4
            let r = 0.32 + 0.12 * ((fi * 0.37).truncatingRemainder(dividingBy: 1))
            let x = size.width / 2 + cos(a) * size.width * r
            let y = size.height * 0.5 + sin(a) * size.height * r * 0.8
            let p = (t * 0.5 + fi / 10).truncatingRemainder(dividingBy: 1)
            g.opacity = cheer.alpha * (0.3 + 0.7 * abs(sin(p * Ease.tau)))
            let s = i % 3 == 0 ? 2.2 : 1.5
            g.fill(Path(ellipseIn: CGRect(x: x - s, y: y - s, width: s * 2, height: s * 2)), with: .color(Color(hex: 0xFFF3C9)))
        }
    }

    static func front(_ frames: [RigFrame], t: Double, ctx: GraphicsContext, size: CGSize) {
        guard let tuck = frames.first(where: { $0.pose == .tuck }), tuck.alpha > 0.5 else { return }
        for i in 0..<2 {
            let p = (t * 0.6 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
            var g = ctx
            g.opacity = sin(p * .pi) * tuck.alpha
            let text = Text(i == 0 ? "Z" : "z").font(.system(size: i == 0 ? 14 : 11, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: 0xBFD0F2))
            g.draw(text, at: CGPoint(x: size.width * 0.78 + p * 8, y: size.height * 0.3 - p * 18 - Double(i) * 6))
        }
    }

    static func lanternGlow(_ map: (Double, Double) -> CGPoint, alpha: Double, t: Double, ctx: GraphicsContext) {
        let c = map(0.13, 0.72)
        let k = (0.75 + 0.25 * sin(t * 5)) * alpha
        var g = ctx
        g.blendMode = .screen
        let r: CGFloat = 34
        g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
               with: .radialGradient(Gradient(colors: [Color(hex: 0xFFD682, opacity: 0.55 * k), Color(hex: 0xFFD682, opacity: 0)]),
                                     center: c, startRadius: 0, endRadius: r))
    }
}
