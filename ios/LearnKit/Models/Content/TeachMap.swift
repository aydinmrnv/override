import Foundation

/// A world map with places on it, and the way between two of them when the point is how far
/// apart they are (docs/05-exercise-types.md, "Pictures").
public struct TeachMap: Codable, Hashable, Sendable {
    public struct Place: Codable, Hashable, Sendable {
        public let name: String
        public let latitude: Double
        public let longitude: Double

        public init(name: String, latitude: Double, longitude: Double) {
            self.name = name
            self.latitude = latitude
            self.longitude = longitude
        }
    }

    /// Zero-based indices of `places`.
    public struct Trip: Codable, Hashable, Sendable {
        public let from: Int
        public let to: Int

        public init(from: Int, to: Int) {
            self.from = from
            self.to = to
        }
    }

    public static let maxPlaces = 10

    public let places: [Place]
    public let trip: Trip?
    /// Zero-based index of the place the text talks about.
    public let active: Int?

    public init(places: [Place], trip: Trip? = nil, active: Int? = nil) {
        self.places = places
        self.trip = trip
        self.active = active
    }

    /// The length of the trip in km along the shortest way around the globe. Worked out here, so
    /// the picture can't show a wrong number.
    public var kilometers: Double? {
        guard let trip else { return nil }
        return Self.angle(from: places[trip.from], to: places[trip.to]) * 6_371
    }

    /// Points along the shortest way around the globe, ends included.
    public func path(points: Int) -> [Place] {
        guard let trip, points > 1 else { return [] }
        let (start, end) = (places[trip.from], places[trip.to])
        let angle = Self.angle(from: start, to: end)
        guard angle > 0 else { return [start, end] }
        let (a, b) = (Self.vector(start), Self.vector(end))
        return (0..<points).map { index in
            let share = Double(index) / Double(points - 1)
            let (p, q) = (sin((1 - share) * angle) / sin(angle), sin(share * angle) / sin(angle))
            let (x, y, z) = (p * a.x + q * b.x, p * a.y + q * b.y, p * a.z + q * b.z)
            return Place(
                name: "", latitude: atan2(z, (x * x + y * y).squareRoot()) * 180 / .pi,
                longitude: atan2(y, x) * 180 / .pi
            )
        }
    }

    private static func vector(_ place: Place) -> (x: Double, y: Double, z: Double) {
        let (latitude, longitude) = (place.latitude * .pi / 180, place.longitude * .pi / 180)
        return (cos(latitude) * cos(longitude), cos(latitude) * sin(longitude), sin(latitude))
    }

    private static func angle(from start: Place, to end: Place) -> Double {
        let (a, b) = (vector(start), vector(end))
        return acos(min(1, max(-1, a.x * b.x + a.y * b.y + a.z * b.z)))
    }

    /// What is wrong with this picture, or `nil`.
    var problem: String? {
        if !(1...Self.maxPlaces).contains(places.count) { return "a map has 1 to \(Self.maxPlaces) places" }
        // The part of the world the map shows.
        if !places.allSatisfy({ (-57...78).contains($0.latitude) && (-180...180).contains($0.longitude) }) {
            return "a place must be on the map"
        }
        if let trip, trip.from == trip.to || !places.indices.contains(trip.from) || !places.indices.contains(trip.to) {
            return "a trip goes from one place to another"
        }
        if let active, !places.indices.contains(active) { return "active must point at a place" }
        return nil
    }
}
