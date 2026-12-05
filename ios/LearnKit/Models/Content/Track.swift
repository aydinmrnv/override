import Foundation

/// A track grouping units (docs/12-data-models.md, Track). Launch units have no track, so
/// packs usually carry an empty `tracks` list.
public struct Track: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    public let order: Int
    public let isFree: Bool
    public let unitIds: [String]

    public init(id: String, title: String, summary: String, order: Int, isFree: Bool, unitIds: [String]) {
        self.id = id
        self.title = title
        self.summary = summary
        self.order = order
        self.isFree = isFree
        self.unitIds = unitIds
    }
}
