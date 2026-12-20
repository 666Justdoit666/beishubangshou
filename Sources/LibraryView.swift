import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var store: Store
    @State private var showImporter = false
    @State private var showPaste = false
    @State private var pasteText = ""
    @State private var searchKey = ""
    @State private var selectedCard: StudyCard?
    @State private var toast: String?

    private var courses: [String] {
        var set: [String] = []
        for c in store.cards where !set.contains(c.course) { set.append(c.course) }
        return set
    }

    private var filtered: [StudyCard] {
        if searchKey.isEmpty { return store.cards }
        return store.cards.filter { $0.title.contains(searchKey) || $0.content.contains(searchKey) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                importSection
                searchField
                if filtered.isEmpty {
                    GlassCard {
                        VStack(spacing: 8) {
                            Text("📭").font(.system(size: 30))
                            Text("还没有卡片，先导入一份资料吧")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                } else {
                    ForEach(courses, id: \.self) { course in
                        courseSection(course)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [.text, .plainText, .pdf, .data],
                      allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .sheet(isPresented: $showPaste) {
            NavigationStack {
                TextEditor(text: $pasteText)
                    .padding()
                    .navigationTitle("粘贴文本导入")
                    .navInline()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("导入") {
                                let cards = TextParser.parse(pasteText)
                                store.addCards(cards)
                                toast = "已生成 \(cards.count) 张卡片"
                                pasteText = ""
                                showPaste = false
                            }
                        }
                        ToolbarItem(placement: .cancellationAction) {
                            Button("取消") { showPaste = false }
                        }
                    }
            }
        }
        .sheet(item: $selectedCard) { card in
            CardDetailView(card: card)
        }
        .overlay(alignment: .bottom) {
            if let t = toast {
                Text(t)
                    .font(.footnote)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Capsule().fill(.black.opacity(0.75)))
                    .foregroundColor(.white)
                    .padding(.bottom, 12)
                    .transition(.opacity)
            }
        }
    }

    private var searchField: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索标题或内容", text: $searchKey)
                .textFieldStyle(.plain)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }

    private var importSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("导入资料")
                    .font(.subheadline).fontWeight(.semibold)
                HStack(spacing: 10) {
                    GradientButton(title: "选择文件", icon: "doc.fill") {
                        showImporter = true
                    }
                    GradientButton(title: "粘贴文本", icon: "doc.on.clipboard") {
                        showPaste = true
                    }
                }
                Text("支持 TXT / Markdown / Word(.docx) / PDF，自动按章节切分卡片")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func courseSection(_ course: String) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("📘 \(course)")
                        .font(.subheadline).fontWeight(.semibold)
                    Spacer()
                    Text("\(store.cards.filter { $0.course == course }.count) 张")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(filtered.filter { $0.course == course }.prefix(20)) { card in
                    Button {
                        selectedCard = card
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                if card.favorite {
                                    Text("⭐")
                                        .font(.footnote)
                                }
                                Text(card.title)
                                    .font(.footnote).fontWeight(.semibold)
                                    .lineLimit(1)
                                Spacer()
                                if card.done {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption).foregroundColor(.green)
                                } else if card.isDue {
                                    Text("待复习")
                                        .font(.system(size: 10))
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Capsule().fill(Color.pink.opacity(0.2)))
                                        .foregroundColor(.pink)
                                }
                            }
                            Text(card.content)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10)
                            .fill(Color.white.opacity(0.05)))
                        .foregroundColor(.primary)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                if store.cards.filter({ $0.course == course }).count > 20 {
                    Text("仅显示前 20 张，共 \(store.cards.filter { $0.course == course }.count) 张")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: 文件导入

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let e):
            toast = "选择失败：\(e.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            do {
                let data = try Data(contentsOf: url)
                let ext = url.pathExtension.lowercased()
                var cards: [StudyCard] = []
                let name = url.deletingPathExtension().lastPathComponent
                switch ext {
                case "txt", "md", "markdown":
                    let text = decodeText(data)
                    cards = TextParser.parse(text, course: name)
                case "docx":
                    cards = DocumentParser.cardsFrom(docxData: data, course: name)
                case "pdf":
                    if let doc = PDFDocument(data: data) {
                        var text = ""
                        for i in 0..<min(doc.pageCount, 100) {
                            if let page = doc.page(at: i), let s = page.string {
                                text += s + "\n"
                            }
                        }
                        cards = DocumentParser.cardsFrom(pdfText: text, course: name)
                    }
                default:
                    let text = String(data: data, encoding: .utf8) ?? ""
                    cards = TextParser.parse(text, course: name)
                }
                if cards.isEmpty {
                    toast = "未能从文件中解析出卡片内容"
                } else {
                    store.addCards(cards)
                    toast = "导入成功：\(cards.count) 张卡片"
                }
            } catch {
                toast = "读取失败：\(error.localizedDescription)"
            }
        }
    }
}

// MARK: - 卡片详情

struct CardDetailView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let card: StudyCard
    @State private var speech: SpeechHelper?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(card.title)
                            .font(.headline)
                        Spacer()
                        Button {
                            store.toggleFavorite(card)
                        } label: {
                            Image(systemName: card.favorite ? "star.fill" : "star")
                                .foregroundColor(.yellow)
                        }
                    }
                    Text(card.course)
                        .font(.caption).foregroundStyle(.secondary)
                    Text(card.content)
                        .font(.system(size: CGFloat(store.fontSize), weight: .regular))
                        .lineSpacing(6)
                    HStack {
                        GradientButton(title: "标记已背", icon: "checkmark") {
                            store.markStudied(card)
                            dismiss()
                        }
                        GradientButton(title: "朗读", icon: "speaker.wave.3.fill") {
                            if speech == nil { speech = SpeechHelper() }
                            speech?.speak(card.title + "。" + card.content, rate: store.speechRate)
                        }
                        GradientButton(title: "删除", icon: "trash") {
                            store.deleteCard(card)
                            dismiss()
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("卡片详情")
            .navInline()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onDisappear { speech?.stop() }
        }
        .frame(minWidth: 320, minHeight: 420)
    }
}

// MARK: - 文本编码辅助（UTF-8 优先，GBK 兜底）

extension LibraryView {
    func decodeText(_ data: Data) -> String {
        if let s = String(data: data, encoding: .utf8) { return s }
        let gbk = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        return String(data: data, encoding: gbk) ?? ""
    }
}
