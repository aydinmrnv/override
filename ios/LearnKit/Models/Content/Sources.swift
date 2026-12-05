import Foundation

/// A trusted source an item or unit is grounded in (docs/12-data-models.md, `basedOn`).
public struct BasedOn: Codable, Hashable, Sendable {
    public let label: String
    public let url: URL

    public init(label: String, url: URL) {
        self.label = label
        self.url = url
    }
}

/// Pipeline verification metadata written back to an item (docs/07-content-pipeline.md).
public struct Verification: Codable, Hashable, Sendable {
    public let passed: Bool
    public let checks: [String]
    /// ISO 8601 timestamp, kept as text so any precision the pipeline writes decodes.
    public let verifiedAt: String
    public let pipelineVersion: String

    public init(passed: Bool, checks: [String], verifiedAt: String, pipelineVersion: String) {
        self.passed = passed
        self.checks = checks
        self.verifiedAt = verifiedAt
        self.pipelineVersion = pipelineVersion
    }
}
