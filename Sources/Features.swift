import SwiftUI
import AVFoundation

// MARK: - 朗读

final class SpeechHelper {
    private let synth = AVSpeechSynthesizer()

    func speak(_ text: String, rate: Double) {
        stop()
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        u.rate = Float(max(0.1, min(1.0, rate)) * 0.5 + 0.1)
        u.pitchMultiplier = 1.0
        synth.speak(u)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
    }
}

// MARK: - 复习页（艾宾浩斯）

struct ReviewView: View {
    @EnvironmentObject private var store: Store
    @State private var revealed = false
    @State private var speaking = false
    @State private var speech = SpeechHelper()

    private var due: [StudyCard] { store.dueCards }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                summaryCard
                if let card = due.first {
                    reviewCard(card)
                } else {
                    GlassCard {
                        VStack(spacing: 8) {
                            Text("🎉").font(.system(size: 32))
                            Text("今日复习已清空，太棒了！")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                    }
                }
                planCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .onDisappear { speech.stop() }
    }

    private var summaryCard: some View {
        GlassCard {
            HStack {
                stat("待复习", "\(due.count)", .pink)
                Divider().frame(height: 28)
                stat("今日已复习", "\(store.todayRecord.reviewed)", .purple)
                Divider().frame(height: 28)
                stat("间隔", due.first?.intervalText ?? "-", .blue)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func stat(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(spacing: 4) {
            Text(v).font(.headline).fontWeight(.bold).foregroundColor(c)
            Text(t).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func reviewCard(_ card: StudyCard) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(card.title).font(.subheadline).fontWeight(.semibold)
                    Spacer()
                    Text("第 \(card.reviewStage + 1)/7 轮")
                        .font(.system(size: 11))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Color.purple.opacity(0.18)))
                        .foregroundColor(.purple)
                }
                if revealed {
                    Text(card.content)
                        .font(.system(size: CGFloat(store.fontSize)))
                        .lineSpacing(6)
                        .transition(.opacity)
                } else {
                    VStack(spacing: 8) {
                        Text("回想一下上面的内容…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                    }
                    .frame(maxWidth: .infinity)
                }

                HStack(spacing: 10) {
                    GradientButton(title: revealed ? "记住 ✓" : "显示内容", icon: revealed ? "hand.thumbsup" : "eye") {
                        if revealed {
                            store.markReviewed(card, remembered: true)
                            revealed = false
                        } else {
                            withAnimation { revealed = true }
                        }
                    }
                    if revealed {
                        GradientButton(title: "忘了") {
                            store.markReviewed(card, remembered: false)
                            revealed = false
                        }
                    }
                    GradientButton(title: speaking ? "停止" : "朗读", icon: "speaker.wave.3.fill") {
                        if speaking {
                            speech.stop()
                            speaking = false
                        } else {
                            speech.speak(card.title + "。" + card.content, rate: store.speechRate)
                            speaking = true
                        }
                    }
                }
            }
        }
    }

    private var planCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("复习计划（艾宾浩斯）")
                    .font(.subheadline).fontWeight(.semibold)
                let upcoming = store.cards.filter { !$0.done }.prefix(8)
                if upcoming.isEmpty {
                    Text("暂无待复习卡片")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(upcoming) { card in
                    HStack {
                        Circle()
                            .fill(card.isDue ? Color.pink : Color.purple.opacity(0.5))
                            .frame(width: 8, height: 8)
                        Text(card.title).font(.footnote).lineLimit(1)
                        Spacer()
                        Text(card.isDue ? "现在" : card.intervalText)
                            .font(.system(size: 11))
                            .foregroundStyle(card.isDue ? .pink : .secondary)
                    }
                }
            }
        }
    }
}

// MARK: - 番茄钟

struct PomoView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var total: Int = 25 * 60
    @State private var remain: Int = 25 * 60
    @State private var running = false
    @State private var isBreak = false
    @State private var timer: AnyCancellable?

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 16)
                    Circle()
                        .trim(from: 0, to: total > 0 ? Double(remain) / Double(total) : 0)
                        .stroke(
                            LinearGradient(colors: isBreak ? [.teal, .blue] : [.orange, .pink],
                                           startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 16, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.9), value: remain)
                    VStack(spacing: 6) {
                        Text(timeText)
                            .font(.system(size: 44, design: .rounded))
                            .fontWeight(.bold)
                            .monospacedDigit()
                        Text(isBreak ? "休息一下" : "专注背书中")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 240, height: 240)
                .padding(.top, 30)

                HStack(spacing: 14) {
                    GradientButton(title: running ? "暂停" : "开始", icon: running ? "pause.fill" : "play.fill") {
                        running ? pause() : start()
                    }
                    GradientButton(title: isBreak ? "切回专注" : "切换休息") {
                        toggleBreak()
                    }
                }
                .padding(.horizontal, 24)

                Text("专注 25 分钟 · 休息 5 分钟，一轮结束自动提醒")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .navigationTitle("番茄钟")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        timer?.cancel()
                        dismiss()
                    }
                }
            }
            .onDisappear { timer?.cancel() }
        }
        .frame(minWidth: 320, minHeight: 460)
    }

    private var timeText: String {
        String(format: "%02d:%02d", remain / 60, remain % 60)
    }

    private func start() {
        running = true
        timer?.cancel()
        timer = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                if remain > 0 {
                    remain -= 1
                } else {
                    toggleBreak()
                }
            }
    }

    private func pause() {
        running = false
        timer?.cancel()
        timer = nil
    }

    private func toggleBreak() {
        isBreak.toggle()
        total = isBreak ? 5 * 60 : 25 * 60
        remain = total
        if !running { start() }
    }
}

// MARK: - 速记挑战

struct MemoChallengeView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var card: StudyCard?
    @State private var input = ""
    @State private var phase = 0 // 0选卡 1输入 2对比
    @State private var countdown = 60
    @State private var timer: AnyCancellable?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if phase == 0 { pickList }
                    if phase == 1, let c = card { memorize(c) }
                    if phase == 2, let c = card { compare(c) }
                }
                .padding(16)
            }
            .navigationTitle("速记挑战")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        timer?.cancel()
                        dismiss()
                    }
                }
            }
            .onDisappear { timer?.cancel() }
        }
        .frame(minWidth: 320, minHeight: 460)
    }

    private var pickList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("选一张卡片开始挑战（60 秒记忆后默写）")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach(store.cards.prefix(12)) { c in
                Button {
                    card = c
                    phase = 1
                    countdown = 60
                    startTimer()
                } label: {
                    Text(c.title)
                        .font(.footnote)
                        .lineLimit(1)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.07)))
                        .foregroundColor(.primary)
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
    }

    private func memorize(_ c: StudyCard) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(c.title).font(.subheadline).fontWeight(.semibold)
                    Spacer()
                    Text("\(countdown)s")
                        .font(.headline).monospacedDigit()
                        .foregroundColor(countdown <= 10 ? .pink : .purple)
                }
                Text(c.content)
                    .font(.system(size: CGFloat(store.fontSize)))
                    .lineSpacing(6)
                GradientButton(title: "我记住了，开始默写") {
                    timer?.cancel()
                    phase = 2
                }
            }
        }
    }

    private func compare(_ c: StudyCard) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("你的默写")
                    .font(.subheadline).fontWeight(.semibold)
                TextEditor(text: $input)
                    .frame(minHeight: 100)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                Text("原文").font(.subheadline).fontWeight(.semibold)
                Text(c.content)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .lineSpacing(5)
                HStack(spacing: 10) {
                    GradientButton(title: "完成挑战") {
                        store.bumpXPWith(8)
                        phase = 0
                        input = ""
                    }
                    GradientButton(title: "再挑战一次", icon: "arrow.clockwise") {
                        card = c
                        phase = 1
                        countdown = 60
                        startTimer()
                    }
                }
            }
        }
    }

    private func startTimer() {
        timer?.cancel()
        timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect().sink { _ in
            if countdown > 0 { countdown -= 1; if countdown == 0 { phase = 2 } }
        }
    }
}

// MARK: - 朗读背诵页

struct SpeechView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var card: StudyCard?
    @State private var speech = SpeechHelper()

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let c = card {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(c.title).font(.headline)
                            Text(c.content)
                                .font(.system(size: CGFloat(store.fontSize)))
                                .lineSpacing(6)
                        }
                    }
                    HStack(spacing: 12) {
                        GradientButton(title: "开始朗读", icon: "play.fill") {
                            speech.speak(c.title + "。" + c.content, rate: store.speechRate)
                        }
                        GradientButton(title: "停止", icon: "stop.fill") {
                            speech.stop()
                        }
                    }
                } else {
                    Text("先在课程库选择一张卡片，这里直接朗读助记")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
                Spacer()
            }
            .padding(16)
            .navigationTitle("朗读背诵")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { speech.stop(); dismiss() }
                }
            }
        }
        .frame(minWidth: 320, minHeight: 380)
    }
}

// MARK: - 全局搜索

struct SearchView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""

    private var results: [StudyCard] {
        guard !key.isEmpty else { return [] }
        return store.cards.filter { $0.title.contains(key) || $0.content.contains(key) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("搜索所有卡片", text: $key)
                        .textFieldStyle(.plain)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))

                List(results) { c in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(c.title).font(.subheadline).fontWeight(.semibold)
                        Text(c.content).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    .listRowBackground(Color.white.opacity(0.06))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
            }
            .padding(16)
            .navigationTitle("全局搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .frame(minWidth: 340, minHeight: 440)
    }
}

// MARK: - Store 扩展（速记用）

extension Store {
    func bumpXPWith(_ n: Int) {
        xp += n
        save()
    }
}
