import SwiftUI

/// Renders a subset of GitHub-flavored Markdown as styled SwiftUI views: ATX
/// headings (#…######), unordered lists (`-` / `*`), horizontal rules (---),
/// blank-line-delimited paragraphs, and inline syntax (bold, italic, links,
/// inline code) within each block. Tuned for the appraisal text Claude
/// produces — not a full Markdown engine.
struct MarkdownText: View {
    let markdown: String
    var paragraphFont: Font = .callout

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(MarkdownParser.parse(markdown).enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(inline(text))
                .font(headingFont(level))
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, level <= 2 ? 6 : 2)

        case .paragraph(let text):
            Text(inline(text))
                .font(paragraphFont)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .bulletList(let items):
            VStack(alignment: .leading, spacing: 4) {
                ForEach(items.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•")
                            .foregroundStyle(.secondary)
                        Text(inline(items[i]))
                            .font(paragraphFont)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

        case .rule:
            Divider()
                .padding(.vertical, 2)

        case .table(let headers, let rows):
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    ForEach(headers.indices, id: \.self) { i in
                        Text(inline(headers[i]))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Divider().gridCellColumns(max(1, headers.count))
                ForEach(rows.indices, id: \.self) { ri in
                    GridRow {
                        ForEach(rows[ri].indices, id: \.self) { ci in
                            Text(inline(rows[ri][ci]))
                                .font(paragraphFont)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(12)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func inline(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: return .title2
        case 2: return .title3
        default: return .headline
        }
    }
}

enum MarkdownBlock {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bulletList([String])
    case rule
    case table(headers: [String], rows: [[String]])
}

enum MarkdownParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        let lines = source.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var paragraphLines: [String] = []
        var bulletItems: [String] = []

        func flushParagraph() {
            if !paragraphLines.isEmpty {
                blocks.append(.paragraph(paragraphLines.joined(separator: " ")))
                paragraphLines.removeAll()
            }
        }
        func flushBullets() {
            if !bulletItems.isEmpty {
                blocks.append(.bulletList(bulletItems))
                bulletItems.removeAll()
            }
        }

        var i = 0
        while i < lines.count {
            let line = lines[i].trimmingCharacters(in: .whitespaces)

            if line.isEmpty {
                flushParagraph()
                flushBullets()
                i += 1
                continue
            }

            if line == "---" || line == "***" || line == "___" {
                flushParagraph()
                flushBullets()
                blocks.append(.rule)
                i += 1
                continue
            }

            // Table: |...| header row immediately followed by a |---|---| separator row.
            if isPipeRow(line), i + 1 < lines.count {
                let sep = lines[i + 1].trimmingCharacters(in: .whitespaces)
                if isSeparatorRow(sep) {
                    flushParagraph()
                    flushBullets()
                    let headers = parsePipeRow(line)
                    var rows: [[String]] = []
                    var j = i + 2
                    while j < lines.count {
                        let r = lines[j].trimmingCharacters(in: .whitespaces)
                        guard isPipeRow(r) else { break }
                        rows.append(parsePipeRow(r))
                        j += 1
                    }
                    blocks.append(.table(headers: headers, rows: rows))
                    i = j
                    continue
                }
            }

            if line.hasPrefix("#") {
                let hashes = line.prefix { $0 == "#" }
                let level = min(hashes.count, 6)
                let rest = line.dropFirst(hashes.count)
                if rest.first == " " || rest.isEmpty {
                    flushParagraph()
                    flushBullets()
                    let text = rest.trimmingCharacters(in: .whitespaces)
                    blocks.append(.heading(level: level, text: text))
                    i += 1
                    continue
                }
            }

            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                flushParagraph()
                let item = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                bulletItems.append(item)
                i += 1
                continue
            }

            flushBullets()
            paragraphLines.append(line)
            i += 1
        }

        flushParagraph()
        flushBullets()
        return blocks
    }

    private static func isPipeRow(_ line: String) -> Bool {
        line.hasPrefix("|") && line.hasSuffix("|") && line.count >= 2
    }

    private static func isSeparatorRow(_ line: String) -> Bool {
        guard isPipeRow(line) else { return false }
        let cells = parsePipeRow(line)
        guard !cells.isEmpty else { return false }
        return cells.allSatisfy { cell in
            let stripped = cell.replacingOccurrences(of: ":", with: "")
            return !stripped.isEmpty && stripped.allSatisfy { $0 == "-" }
        }
    }

    private static func parsePipeRow(_ line: String) -> [String] {
        var s = Substring(line)
        if s.hasPrefix("|") { s = s.dropFirst() }
        if s.hasSuffix("|") { s = s.dropLast() }
        return s.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
