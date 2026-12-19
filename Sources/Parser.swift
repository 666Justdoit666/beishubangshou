import Foundation
import Compression

/// 文本 → 卡片解析器（与鸿蒙/安卓/Windows 端同一策略）
enum TextParser {
    /// 按空行/编号/标题行切分文本生成卡片
    static func parse(_ text: String, course: String = "默认课程") -> [StudyCard] {
        var cards: [StudyCard] = []
        let cleaned = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return cards }

        var blocks: [String] = []
        var current = ""

        for line in cleaned.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.isEmpty {
                if !current.isEmpty { blocks.append(current); current = "" }
            } else if isTitleLine(t), !current.isEmpty {
                blocks.append(current)
                current = t
            } else {
                if current.isEmpty { current = t } else { current += "\n" + t }
            }
            // 单块过长强制切分
            if current.count > 600 {
                blocks.append(current)
                current = ""
            }
        }
        if !current.isEmpty { blocks.append(current) }

        for block in blocks {
            let b = block.trimmingCharacters(in: .whitespacesAndNewlines)
            guard b.count >= 4 else { continue }
            var title = "卡片 \(cards.count + 1)"
            var content = b
            let lines = b.components(separatedBy: "\n")
            if let first = lines.first, first.count <= 30, lines.count > 1 {
                title = first
                content = lines.dropFirst().joined(separator: "\n")
            }
            cards.append(StudyCard(title: title, content: content, course: course))
        }
        return cards
    }

    /// 形如 "第X章"、"一、"、"1."、"（一）" 的行视为新卡片标题
    private static func isTitleLine(_ line: String) -> Bool {
        if line.count > 30 { return false }
        let patterns = [
            "^第[一二三四五六七八九十百千0-9]+[章节讲单元课部分篇]",
            "^[0-9]+[.、．]",
            "^[一二三四五六七八九十]+[、.．]",
            "^（[一二三四五六七八九十0-9]+）",
            "^\\([一二三四五六七八九十0-9]+\\)",
            "^\\[[0-9]+\\]",
        ]
        for p in patterns {
            if line.range(of: p, options: .regularExpression) != nil { return true }
        }
        return false
    }
}

/// DOCX / PDF 提取的原始文本走同一解析器
enum DocumentParser {
    static func cardsFrom(docxData: Data, course: String) -> [StudyCard] {
        let text = DocxParser.extractText(from: docxData)
        return TextParser.parse(text, course: course)
    }

    static func cardsFrom(pdfText: String, course: String) -> [StudyCard] {
        return TextParser.parse(pdfText, course: course)
    }
}

/// 零依赖 DOCX 解析：手工解析 zip 中央目录 + Compression 框架 inflate + 提取 <w:t>
enum DocxParser {
    static func extractText(from data: Data) -> String {
        guard let xml = unzipEntry(named: "word/document.xml", from: data) else { return "" }
        return extractWText(xmlString: String(data: xml, encoding: .utf8) ?? "")
    }

    // MARK: - <w:t> 文本提取

    static func extractWText(xmlString: String) -> String {
        var out = ""
        var paragraphs: [String] = []
        // 按 <w:p ...>...</w:p> 分段
        let paraPattern = "<w:p[\\s\\S]*?</w:p>"
        let paras = matches(in: xmlString, pattern: paraPattern)
        if paras.isEmpty {
            let tPattern = "<w:t[^>]*>([\\s\\S]*?)</w:t>"
            for m in matches(in: xmlString, pattern: tPattern) {
                out += stripTags(m)
            }
            return decodeEntities(out)
        }
        for p in paras {
            var line = ""
            let tPattern = "<w:t[^>]*>([\\s\\S]*?)</w:t>"
            for m in matches(in: p, pattern: tPattern) {
                line += stripTags(m)
            }
            paragraphs.append(decodeEntities(line))
        }
        return paragraphs.joined(separator: "\n")
    }

    private static func stripTags(_ s: String) -> String {
        return s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    }

    private static func matches(in s: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = s as NSString
        var out: [String] = []
        for m in regex.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out.append(ns.substring(with: m.range))
        }
        return out
    }

    private static func decodeEntities(_ s: String) -> String {
        var r = s
        r = r.replacingOccurrences(of: "&lt;", with: "<")
        r = r.replacingOccurrences(of: "&gt;", with: ">")
        r = r.replacingOccurrences(of: "&quot;", with: "\"")
        r = r.replacingOccurrences(of: "&apos;", with: "'")
        r = r.replacingOccurrences(of: "&#10;", with: "\n")
        r = r.replacingOccurrences(of: "&amp;", with: "&")
        return r
    }

    // MARK: - 最小 zip 读取器

    /// 在 zip 数据中解出指定条目（DOCX 只需 document.xml）
    static func unzipEntry(named name: String, from data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard let eocd = findEOCD(bytes) else { return nil }

        func u32(_ off: Int) -> Int {
            Int(bytes[off]) | Int(bytes[off + 1]) << 8 | Int(bytes[off + 2]) << 16 | Int(bytes[off + 3]) << 24
        }
        func u16(_ off: Int) -> Int {
            Int(bytes[off]) | Int(bytes[off + 1]) << 8
        }

        var offset = eocd + 22 - 4 // eocd 指向签名处，中央目录在 eocd+4 后... 用 cdOffset 字段
        // EOCD: sig(4) disk(2) cdDisk(2) cdCountDisk(2) cdCount(2) cdSize(4) cdOffset(4)
        let cdCount = u16(eocd + 10)
        let cdOffset = u32(eocd + 16)
        offset = cdOffset

        for _ in 0..<cdCount {
            guard offset + 46 <= bytes.count, u32(offset) == 0x02014b50 else { break }
            let method = u16(offset + 10)
            let compSize = u32(offset + 20)
            let nameLen = u16(offset + 28)
            let extraLen = u16(offset + 30)
            let commentLen = u16(offset + 32)
            let localOffset = u32(offset + 42)
            guard offset + 46 + nameLen <= bytes.count else { break }
            let entryName = String(bytes: bytes[(offset + 46)..<(offset + 46 + nameLen)], encoding: .utf8)
                ?? String(bytes: bytes[(offset + 46)..<(offset + 46 + nameLen)], encoding: .ascii) ?? ""
            if entryName == name {
                return readLocalEntry(at: localOffset, method: method, compSize: compSize, bytes: bytes)
            }
            offset += 46 + nameLen + extraLen + commentLen
        }
        return nil
    }

    private static func readLocalEntry(at localOffset: Int, method: Int, compSize: Int, bytes: [UInt8]) -> Data? {
        func u16(_ off: Int) -> Int { Int(bytes[off]) | Int(bytes[off + 1]) << 8 }
        func u32(_ off: Int) -> Int {
            Int(bytes[off]) | Int(bytes[off + 1]) << 8 | Int(bytes[off + 2]) << 16 | Int(bytes[off + 3]) << 24
        }
        guard localOffset + 30 <= bytes.count, u32(localOffset) == 0x04034b50 else { return nil }
        let nameLen = u16(localOffset + 26)
        let extraLen = u16(localOffset + 28)
        let dataStart = localOffset + 30 + nameLen + extraLen
        guard dataStart + compSize <= bytes.count else { return nil }

        let compressed = Data(bytes[dataStart..<(dataStart + compSize)])
        if method == 0 { // stored
            return compressed
        }
        if method == 8 { // deflate（raw，Compression 的 ZLIB 即 raw deflate）
            return inflate(compressed)
        }
        return nil
    }

    private static func inflate(_ input: Data) -> Data? {
        guard input.count > 0 else { return nil }
        // 预估解压上限：先尝试 8 倍，不够再放大
        var cap = max(input.count * 8, 65536)
        for _ in 0..<4 {
            var dst = Data(count: cap)
            let result = dst.withUnsafeMutableBytes { db -> Int in
                input.withUnsafeBytes { sb -> Int in
                    guard let sp = sb.bindMemory(to: UInt8.self).baseAddress,
                          let dp = db.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                    return compression_decode_buffer(dp, cap, sp, input.count,
                                                     nil, COMPRESSION_ZLIB)
                }
            }
            if result > 0 && result < cap {
                dst.removeSubrange(result..<dst.count)
                return dst
            }
            cap *= 4
        }
        return nil
    }

    private static func findEOCD(_ bytes: [UInt8]) -> Int? {
        guard bytes.count > 22 else { return nil }
        let start = max(0, bytes.count - 66000)
        var i = bytes.count - 22
        while i >= start {
            if bytes[i] == 0x50, bytes[i + 1] == 0x4b,
               bytes[i + 2] == 0x05, bytes[i + 3] == 0x06 {
                return i
            }
            i -= 1
        }
        return nil
    }
}
