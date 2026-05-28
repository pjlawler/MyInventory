import Foundation

enum AppraisalConfig {
    /// The Cloudflare Worker endpoint that proxies appraisal requests to Claude.
    /// Deploy `cloudflare-worker/` (see its README), then paste your
    /// `*.workers.dev` URL (or custom domain) here, keeping the `/appraise` path.
    static let endpointURLString = "https://REPLACE-ME.workers.dev/appraise"

    static var endpointURL: URL? { URL(string: endpointURLString) }

    static var isConfigured: Bool { !endpointURLString.contains("REPLACE-ME") }
}
