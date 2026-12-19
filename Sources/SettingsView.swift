import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#else
import UIKit
#endif

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var systemScheme
    @State private var showBackup = false
    @State private var backupText = ""
    @State private var showImportBackup = false
    @State private var importText = ""
    @State private var showImporter = false
    @State private var toast: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                themeCard
                readingCard
                goalCard
                backupCard
                aboutCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $showBackup) { backupSheet }
        .sheet(isPresented: $showImportBackup) { importSheet }
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [.text, .plainText],
                      allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    store.importBackup(text)
                    toast = "备份导入完成"
                } else {
                    toast = "无法读取备份文件"
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let t = toast {
                Text(t)
                    .font(.footnote)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Capsule().fill(.black.opacity(0.75)))
                    .foregroundColor(.white)
                    .padding(.bottom, 12)
            }
        }
    }

    private var themeCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("外观").font(.subheadline).fontWeight(.semibold)
                Picker("主题", selection: $store.themeRaw) {
                    Text("跟随系统").tag(0)
                    Text("浅色").tag(1)
                    Text("深色").tag(2)
                }
                .pickerStyle(.segmented)
                .onChange(of: store.themeRaw) { _ in store.save() }

                Toggle(isOn: $store.glowOn) {
                    Text("沉浸光感粒子").font(.footnote)
                }
                .onChange(of: store.glowOn) { _ in store.save() }
            }
        }
    }

    private var readingCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("阅读与朗读").font(.subheadline).fontWeight(.semibold)
                HStack {
                    Text("字号").font(.footnote)
                    Slider(value: $store.fontSize, in: 12...24, step: 1)
                    Text("\(Int(store.fontSize))").font(.footnote).monospacedDigit()
                }
                .onChange(of: store.fontSize) { _ in store.save() }

                HStack {
                    Text("语速").font(.footnote)
                    Slider(value: $store.speechRate, in: 0.1...1.0)
                }
                .onChange(of: store.speechRate) { _ in store.save() }
            }
        }
    }

    private var goalCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("每日目标").font(.subheadline).fontWeight(.semibold)
                Stepper(value: $store.dailyGoal, in: 1...50, step: 1) {
                    Text("每天 \(store.dailyGoal) 张")
                        .font(.footnote)
                }
                .onChange(of: store.dailyGoal) { _ in store.save() }
            }
        }
    }

    private var backupCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("数据备份").font(.subheadline).fontWeight(.semibold)
                HStack(spacing: 10) {
                    GradientButton(title: "导出备份", icon: "square.and.arrow.up") {
                        backupText = store.backupText()
                        showBackup = true
                    }
                    GradientButton(title: "导入备份", icon: "square.and.arrow.down") {
                        showImporter = true
                    }
                }
            }
        }
    }

    private var aboutCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("关于与联系").font(.subheadline).fontWeight(.semibold)
                Text("背书帮手 Apple 原生版 v1.0 · SwiftUI")
                    .font(.caption).foregroundStyle(.secondary)
                Text("签名：cjl · 由 WorkBuddy 制作与维护")
                    .font(.caption).foregroundStyle(.secondary)
                Button {
                    UIPasteboardHelper.copy("1139290403")
                    toast = "已复制 QQ 群号 1139290403"
                } label: {
                    Label("QQ 群：1139290403（点击复制）", systemImage: "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                Button {
                    UIPasteboardHelper.copy("1615376775")
                    toast = "已复制 QQ 号 1615376775"
                } label: {
                    Label("QQ：1615376775（点击复制）", systemImage: "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var backupSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("以下备份文本已生成，可全选复制保存：")
                    .font(.footnote).foregroundStyle(.secondary)
                TextEditor(text: .constant(backupText))
                    .font(.system(size: 12, design: .monospaced))
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                    .frame(minHeight: 240)
                HStack(spacing: 10) {
                    GradientButton(title: "复制全部", icon: "doc.on.doc") {
                        UIPasteboardHelper.copy(backupText)
                    }
                    #if os(macOS)
                    GradientButton(title: "保存到文稿") {
                        saveBackupToDisk()
                    }
                    #endif
                }
                Spacer()
            }
            .padding(16)
            .navigationTitle("备份")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { showBackup = false }
                }
            }
        }
        .frame(minWidth: 340, minHeight: 420)
    }

    private var importSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("粘贴之前导出的备份文本：")
                    .font(.footnote).foregroundStyle(.secondary)
                TextEditor(text: $importText)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                    .frame(minHeight: 200)
                GradientButton(title: "导入", icon: "square.and.arrow.down") {
                    store.importBackup(importText)
                    toast = "备份导入完成"
                    importText = ""
                    showImportBackup = false
                }
                Spacer()
            }
            .padding(16)
            .navigationTitle("导入备份")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { showImportBackup = false }
                }
            }
        }
        .frame(minWidth: 340, minHeight: 400)
    }

    #if os(macOS)
    private func saveBackupToDisk() {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent("背书帮手备份-\(store.todayKey).txt")
        do {
            try backupText.write(to: url, atomically: true, encoding: .utf8)
            toast = "已保存到：\(url.path)"
        } catch {
            toast = "保存失败：\(error.localizedDescription)"
        }
    }
    #endif
}

/// 剪贴板辅助（iOS/macOS 通用）
enum UIPasteboardHelper {
    static func copy(_ text: String) {
        #if os(macOS)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
