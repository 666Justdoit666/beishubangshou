import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @State private var showPomo = false
    @State private var showMemo = false
    @State private var showSpeech = false
    @State private var showSearch = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                heroCard
                todayGoalCard
                streakCard
                achievementCard
                featureGrid
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $showPomo) { PomoView() }
        .sheet(isPresented: $showMemo) { MemoChallengeView() }
        .sheet(isPresented: $showSpeech) { SpeechView() }
        .sheet(isPresented: $showSearch) { SearchView() }
    }

    // MARK: Hero 渐变卡：等级 + XP 进度

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [
                            Color(red: 0.55, green: 0.40, blue: 1.0),
                            Color(red: 0.92, green: 0.42, blue: 0.72),
                        ], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Text("📖")
                        .font(.system(size: 24))
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 2) {
                    Text("背书帮手")
                        .font(.headline)
                        .fontWeight(.bold)
                    Text("Apple 原生版 · iPhone / iPad / Mac")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            HStack {
                Text("Lv.\(store.level) · \(store.levelTitle)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Spacer()
                Text("XP \(store.xp)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule()
                        .fill(LinearGradient(colors: [
                            Color(red: 0.55, green: 0.40, blue: 1.0),
                            Color(red: 0.92, green: 0.42, blue: 0.72),
                        ], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, geo.size.width * store.levelProgress))
                }
            }
            .frame(height: 8)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(colors: [
                    Color(red: 0.16, green: 0.13, blue: 0.32),
                    Color(red: 0.30, green: 0.15, blue: 0.35),
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 18)
            .strokeBorder(Color.white.opacity(0.15), lineWidth: 1))
    }

    // MARK: 今日目标

    private var todayGoalCard: some View {
        let rec = store.todayRecord
        let done = rec.studied + rec.reviewed
        let ratio = min(1.0, Double(done) / Double(max(1, store.dailyGoal)))
        return GlassCard {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .stroke(Color.purple.opacity(0.2), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: ratio)
                        .stroke(
                            LinearGradient(colors: [.purple, .pink], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(ratio * 100))%")
                        .font(.system(.footnote, design: .rounded))
                        .fontWeight(.bold)
                }
                .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text("今日目标")
                        .font(.subheadline).fontWeight(.semibold)
                    Text("\(done) / \(store.dailyGoal) · 学习\(rec.studied) 复习\(rec.reviewed)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
    }

    // MARK: 7 天打卡

    private var streakCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("连续打卡")
                        .font(.subheadline).fontWeight(.semibold)
                    Spacer()
                    Text("🔥 \(store.streak) 天")
                        .font(.subheadline)
                        .foregroundStyle(.pink)
                        .fontWeight(.bold)
                }
                HStack(spacing: 8) {
                    ForEach(weekDays, id: \.self) { day in
                        let active = store.records.contains { $0.date == day }
                        VStack(spacing: 4) {
                            Circle()
                                .fill(active ? Color.pink : Color.secondary.opacity(0.25))
                                .frame(width: 12, height: 12)
                            Text(shortDay(day))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private var weekDays: [String] {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        let cal = Calendar.current
        return (0..<7).map { off in
            f.string(from: cal.date(byAdding: .day, value: off - 6, to: Date()) ?? Date())
        }
    }

    private func shortDay(_ s: String) -> String {
        guard s.count >= 10 else { return "" }
        return String(s.suffix(5))
    }

    // MARK: 成就徽章

    private var achievementCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("成就徽章")
                    .font(.subheadline).fontWeight(.semibold)
                HStack(spacing: 0) {
                    ForEach(store.achievements, id: \.1) { item in
                        VStack(spacing: 4) {
                            Text(item.0)
                                .font(.system(size: 22))
                                .opacity(item.2 ? 1 : 0.25)
                            Text(item.1)
                                .font(.system(size: 9))
                                .foregroundStyle(item.2 ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    // MARK: 功能网格

    private var featureGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            featureCell("番茄钟", "timer", .orange) { showPomo = true }
            featureCell("速记挑战", "bolt.fill", .yellow) { showMemo = true }
            featureCell("朗读背诵", "speaker.wave.3.fill", .blue) { showSpeech = true }
            featureCell("全局搜索", "magnifyingglass", .green) { showSearch = true }
        }
    }

    private func featureCell(_ title: String, _ icon: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 22))
                    .foregroundColor(color)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.white.opacity(0.08))
            )
            .overlay(RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(PressableButtonStyle())
    }
}
