import SwiftUI
import Combine

// MARK: - 极光流动背景（对应其他三端的极光效果）

struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme
    @State private var t: Double = 0

    private var isDark: Bool { scheme == .dark }

    var body: some View {
        // 基底矩形决定布局尺寸（跟随屏幕），光晕圆全部放 overlay，
        // 避免固定尺寸子视图把 ZStack 撑到超过屏幕宽度
        Rectangle()
            .fill(LinearGradient(
                colors: base,
                startPoint: .topLeading,
                endPoint: .bottomTrailing))
            .overlay {
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [purple.opacity(0.5), .clear],
                                             center: .center, startRadius: 0, endRadius: 320))
                        .frame(width: 640, height: 640)
                        .blur(radius: 70)
                        .offset(x: drift(-140, 90, t), y: drift(-160, 70, t))
                    Circle()
                        .fill(RadialGradient(colors: [magenta.opacity(0.45), .clear],
                                             center: .center, startRadius: 0, endRadius: 280))
                        .frame(width: 560, height: 560)
                        .blur(radius: 70)
                        .offset(x: drift(150, -80, t), y: drift(120, -60, t))
                    Circle()
                        .fill(RadialGradient(colors: [blue.opacity(0.35), .clear],
                                             center: .center, startRadius: 0, endRadius: 300))
                        .frame(width: 600, height: 600)
                        .blur(radius: 80)
                        .offset(x: drift(0, 40, t), y: drift(180, -120, t))
                }
            }
            .onAppear { startTimer() }
            .onDisappear { stopTimer() }
    }

    private var base: [Color] {
        isDark
            ? [Color(red: 0.043, green: 0.055, blue: 0.125), Color(red: 0.08, green: 0.06, blue: 0.16)]
            : [Color(red: 0.93, green: 0.93, blue: 0.98), Color(red: 0.97, green: 0.94, blue: 0.97)]
    }
    private var purple: Color { isDark ? Color(red: 0.42, green: 0.31, blue: 0.94) : Color(red: 0.55, green: 0.45, blue: 0.95) }
    private var magenta: Color { isDark ? Color(red: 0.85, green: 0.31, blue: 0.65) : Color(red: 0.92, green: 0.55, blue: 0.80) }
    private var blue: Color { isDark ? Color(red: 0.22, green: 0.42, blue: 0.85) : Color(red: 0.55, green: 0.70, blue: 0.95) }

    private func drift(_ a: CGFloat, _ b: CGFloat, _ phase: Double) -> CGFloat {
        a + CGFloat(sin(phase * .pi * 2 / 9)) * (b - a)
    }

    private var timer: Timer.TimerPublisher { Timer.publish(every: 1 / 30, on: .main, in: .common) }
    @State private var cancellable: AnyCancellable?

    private func startTimer() {
        cancellable = timer.autoconnect().sink { _ in
            t += 1.0 / 30.0
        }
    }
    private func stopTimer() {
        cancellable?.cancel()
        cancellable = nil
    }
}

// MARK: - 交互粒子系统（环境光尘 + 点击迸发 + 拖尾 + 气态消散）

struct ParticleCanvas: View {
    @State private var particles: [Particle] = []
    @State private var tick = 0
    @State private var nextID = 0

    struct Particle: Identifiable {
        let id: Int
        var x: CGFloat, y: CGFloat
        var vx: CGFloat, vy: CGFloat
        var size: CGFloat
        var life: Double      // 0..1 剩余生命
        var decay: Double
        var hueIndex: Int
    }

    static let palette: [Color] = [
        Color(red: 0.60, green: 0.45, blue: 1.0),
        Color(red: 0.95, green: 0.45, blue: 0.78),
        Color(red: 0.42, green: 0.72, blue: 1.0),
        Color(red: 0.40, green: 0.95, blue: 0.80),
        Color(red: 1.0, green: 0.80, blue: 0.42),
    ]

    var body: some View {
        Canvas { context, size in
            for p in particles {
                let alpha = min(p.life * 1.4, 0.85)
                let color = Self.palette[p.hueIndex % Self.palette.count].opacity(alpha)
                let rect = CGRect(x: p.x - p.size / 2, y: p.y - p.size / 2,
                                  width: p.size, height: p.size)
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onEnded { g in burst(at: g.location) }
        )
        .onReceive(Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()) { _ in
            updateParticles()
        }
        .allowsHitTesting(true)
        .opacity(0.8)
    }

    /// 粒子物理：位置推进 + 环境光尘补充 + 气态消散
    private func updateParticles() {
        let dt = 1.0 / 30.0
        for i in particles.indices {
            particles[i].x += particles[i].vx * dt
            particles[i].y += particles[i].vy * dt
            particles[i].life -= particles[i].decay * dt
        }
        particles.removeAll { $0.life <= 0 || $0.size <= 0 }
        if particles.count < 36, nextID != .max {
            nextID += 1
            let id = nextID
            particles.append(Particle(
                id: id, x: CGFloat.random(in: 20..<380), y: 700 + 10,
                vx: .random(in: -6..<6), vy: .random(in: -22..<(-8)),
                size: .random(in: 2..<5), life: 1.0, decay: .random(in: 0.04..<0.09),
                hueIndex: Int.random(in: 0..<Self.palette.count)))
        }
    }

    private func burst(at point: CGPoint) {
        for _ in 0..<14 {
            nextID += 1
            let id = nextID
            let angle = Double.random(in: 0..<(2 * .pi))
            let speed = CGFloat.random(in: 40..<140)
            particles.append(Particle(
                id: id, x: point.x, y: point.y,
                vx: CGFloat(cos(angle)) * speed, vy: CGFloat(sin(angle)) * speed,
                size: .random(in: 3..<7), life: 1.0, decay: .random(in: 0.9..<1.6),
                hueIndex: Int.random(in: 0..<Self.palette.count)))
        }
    }
}

// MARK: - 跨平台导航修饰符

extension View {
    /// iOS 上标题内联显示；macOS 上 navigationBarTitleDisplayMode 不可用，原样返回
    @ViewBuilder
    func navInline() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

// MARK: - 通用卡片容器

struct GlassCard<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(scheme == .dark
                          ? Color.white.opacity(0.06)
                          : Color.white.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(scheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 1)
            )
    }
}

struct GradientButton: View {
    var title: String
    var icon: String = ""
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if !icon.isEmpty { Image(systemName: icon) }
                Text(title).fontWeight(.semibold)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(LinearGradient(colors: [
                        Color(red: 0.45, green: 0.32, blue: 0.95),
                        Color(red: 0.90, green: 0.36, blue: 0.70),
                    ], startPoint: .leading, endPoint: .trailing))
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
