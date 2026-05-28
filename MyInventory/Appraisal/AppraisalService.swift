import Foundation

struct AppraisalResult: Decodable {
    let estimatedValue: Double
    let replacementValue: Double
    let currency: String
    let summary: String
}

enum AppraisalServiceError: LocalizedError {
    case notConfigured
    case badResponse
    case server(status: Int, message: String)
    case decoding

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "AI appraisal isn't set up yet. Add your Cloudflare Worker URL in AppraisalConfig."
        case .badResponse:
            return "The appraisal service returned an unexpected response."
        case .server(let status, let message):
            return "Appraisal failed (\(status)): \(message)"
        case .decoding:
            return "Couldn't read the appraisal result."
        }
    }
}

enum AppraisalService {
    private struct RequestBody: Encodable {
        let name: String
        let description: String
        let category: String?
        let location: String?
        let condition: String
        let quantity: Int
        let modelNumber: String?
        let serialNumber: String?
        let vendor: String?
        let purchasePrice: Double?
        let purchaseDate: String?
        let currencyCode: String
        let notes: String?
    }

    static func appraise(_ item: Item) async throws -> AppraisalResult {
        guard AppraisalConfig.isConfigured, let url = AppraisalConfig.endpointURL else {
            throw AppraisalServiceError.notConfigured
        }

        let body = RequestBody(
            name: item.name,
            description: item.itemDescription,
            category: item.category?.name,
            location: item.location?.name,
            condition: item.condition.displayName,
            quantity: item.quantity,
            modelNumber: item.modelNumber.isEmpty ? nil : item.modelNumber,
            serialNumber: item.serialNumber.isEmpty ? nil : item.serialNumber,
            vendor: item.vendor.isEmpty ? nil : item.vendor,
            purchasePrice: item.purchasePrice > 0 ? item.purchasePrice : nil,
            purchaseDate: item.purchaseDate.map { ISO8601DateFormatter().string(from: $0) },
            currencyCode: item.currencyCode,
            notes: item.notes.isEmpty ? nil : item.notes
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        request.timeoutInterval = 90

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AppraisalServiceError.badResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AppraisalServiceError.server(status: http.statusCode, message: message)
        }

        do {
            return try JSONDecoder().decode(AppraisalResult.self, from: data)
        } catch {
            throw AppraisalServiceError.decoding
        }
    }
}
