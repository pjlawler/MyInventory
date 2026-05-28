import Foundation
import Vision
import CoreGraphics
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct ReceiptCandidate: Identifiable, Equatable {
    let id: UUID = UUID()
    var vendor: String?
    var purchaseDate: Date?
    var totalPrice: Double?

    var hasAnything: Bool {
        vendor != nil || purchaseDate != nil || totalPrice != nil
    }
}

enum ReceiptOCR {
    static func scan(_ imageData: Data) async -> ReceiptCandidate {
        guard let image = PlatformImage(data: imageData), let cgImage = cgImage(from: image) else {
            return ReceiptCandidate()
        }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return ReceiptCandidate()
        }

        let observations = request.results ?? []
        let lines = observations.compactMap { $0.topCandidates(1).first?.string }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return parse(lines: lines)
    }

    private static func cgImage(from image: PlatformImage) -> CGImage? {
#if canImport(UIKit)
        return image.cgImage
#elseif canImport(AppKit)
        var rect = CGRect(origin: .zero, size: image.size)
        return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
#endif
    }

    private static func parse(lines: [String]) -> ReceiptCandidate {
        var result = ReceiptCandidate()
        result.vendor = detectVendor(lines: lines)
        result.purchaseDate = detectDate(lines: lines)
        result.totalPrice = detectTotal(lines: lines)
        return result
    }

    private static func detectVendor(lines: [String]) -> String? {
        for line in lines.prefix(5) {
            let letterCount = line.filter { $0.isLetter }.count
            if letterCount >= 3 && line.count <= 40 && !looksLikeAddress(line) {
                return line
            }
        }
        return nil
    }

    private static func looksLikeAddress(_ line: String) -> Bool {
        let lower = line.lowercased()
        let hints = ["street", "st.", "ave", "avenue", "road", "blvd", "suite", "ste", "fl ", "phone", "tel:"]
        return hints.contains { lower.contains($0) }
    }

    private static func detectDate(lines: [String]) -> Date? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return nil
        }
        let now = Date()
        let calendar = Calendar.current
        guard let earliest = calendar.date(byAdding: .year, value: -25, to: now),
              let latest = calendar.date(byAdding: .year, value: 2, to: now) else {
            return nil
        }
        for line in lines {
            let range = NSRange(line.startIndex..., in: line)
            let matches = detector.matches(in: line, options: [], range: range)
            for match in matches {
                if let date = match.date, date >= earliest, date <= latest {
                    return date
                }
            }
        }
        return nil
    }

    private static func detectTotal(lines: [String]) -> Double? {
        guard let pattern = try? NSRegularExpression(
            pattern: #"\$?\s*([0-9]+(?:,[0-9]{3})*\.[0-9]{2})"#
        ) else { return nil }

        let totalKeywords = ["total", "amount", "balance due", "balance", "grand total"]
        let skipKeywords = ["subtotal", "tax", "tip", "change"]

        var totalCandidates: [Double] = []
        var fallback: [Double] = []

        for line in lines {
            let lower = line.lowercased()
            let range = NSRange(line.startIndex..., in: line)
            let matches = pattern.matches(in: line, options: [], range: range)
            for match in matches where match.numberOfRanges > 1 {
                guard let r = Range(match.range(at: 1), in: line) else { continue }
                let cleaned = line[r].replacingOccurrences(of: ",", with: "")
                guard let value = Double(cleaned) else { continue }
                fallback.append(value)
                if skipKeywords.contains(where: { lower.contains($0) }) { continue }
                if totalKeywords.contains(where: { lower.contains($0) }) {
                    totalCandidates.append(value)
                }
            }
        }

        if let best = totalCandidates.max() { return best }
        return fallback.max()
    }
}
