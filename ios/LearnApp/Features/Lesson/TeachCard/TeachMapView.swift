import DesignSystem
import Models
import SwiftUI

/// The world in dots, with a few places on it and the way between two of them, drawn for the
/// dark stage. Only the places the text is about have their name on the map. At accessibility
/// text sizes the words stand below it. VoiceOver reads the map as one sentence.
struct TeachMapView: View {
    let map: TeachMap

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: Spacing.sm) {
            WorldDots()
                .fill(LearnColor.stageLine)
                .overlay { drawing }
                .aspectRatio(CGFloat(WorldGrid.columns) / CGFloat(WorldGrid.rows), contentMode: .fit)
                .padding(.vertical, Spacing.sm)
            if dynamicTypeSize.isAccessibilitySize {
                Text(verbatim: summary)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Map: \(summary)", comment: "VoiceOver: a world map on a teach card. The value lists its places, or says from where to where and how far."))
    }

    private var drawing: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            MapTrip(points: map.path(points: 48))
                .stroke(LearnColor.stageMark, style: StrokeStyle(lineWidth: OptionCardMetrics.emphasisBorderWidth, lineCap: .round, lineJoin: .round))
            ForEach(map.places.indices, id: \.self) { index in
                Circle()
                    .fill(index == map.active ? LearnColor.stageMark : LearnColor.textPrimary)
                    .stroke(LearnColor.stage, lineWidth: Size.borderWidth)
                    .frame(width: Spacing.xs, height: Spacing.xs)
                    .position(MapProjection.point(map.places[index], in: rect))
            }
            if !dynamicTypeSize.isAccessibilitySize {
                ForEach(map.places.indices.filter(isNamed), id: \.self) { index in
                    MapLabelLayout(anchor: MapProjection.point(map.places[index], in: rect), isAbove: map.places[index].latitude > 0) {
                        label(map.places[index].name)
                    }
                }
                if let distance, let middle = map.path(points: 3).dropFirst().first {
                    MapLabelLayout(anchor: MapProjection.point(middle, in: rect), isAbove: true) {
                        label(distance)
                    }
                }
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(verbatim: text)
            .font(LearnFont.footnote.weight(.semibold))
            .foregroundStyle(LearnColor.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, Spacing.xxs)
            .background(LearnColor.stage, in: Capsule())
    }

    private func isNamed(_ index: Int) -> Bool {
        index == map.active || index == map.trip?.from || index == map.trip?.to
    }

    // MARK: Words

    private var distance: String? {
        map.kilometers.map { MapDistance.text($0) }
    }

    /// "Paris to Sydney, 17,000 km", or the places with the marked one named as such.
    private var summary: String {
        if let trip = map.trip, let distance {
            let route = String(
                localized: "\(map.places[trip.from].name) to \(map.places[trip.to].name)",
                comment: "Who a message in a teach card's picture goes from and to, such as Browser to Server."
            )
            return "\(route), \(distance)"
        }
        return map.places.indices.map { index in
            let name = map.places[index].name
            return index == map.active ? String(localized: "Highlighted: \(name)") : name
        }
        .formatted(.list(type: .and))
    }
}

nonisolated enum MapDistance {
    /// Rounded to what the reader needs: whole thousands for a trip around the world.
    static func text(_ kilometers: Double) -> String {
        let step: Double = kilometers >= 10_000 ? 1_000 : kilometers >= 1_000 ? 100 : 10
        let rounded = (kilometers / step).rounded() * step
        return String(localized: "\(rounded.formatted()) km", comment: "A distance on a map in a teach card, in kilometers.")
    }
}

nonisolated enum MapProjection {
    /// Degrees are equally wide everywhere, as on the grid of dots.
    static func point(_ place: TeachMap.Place, in rect: CGRect) -> CGPoint {
        let columns = (place.longitude - WorldGrid.west) / WorldGrid.cell
        let rows = (WorldGrid.north - place.latitude) / WorldGrid.cell
        return CGPoint(
            x: rect.minX + rect.width * columns / Double(WorldGrid.columns),
            y: rect.minY + rect.height * rows / Double(WorldGrid.rows)
        )
    }
}

private nonisolated struct WorldDots: Shape {
    func path(in rect: CGRect) -> Path {
        let cell = CGSize(width: rect.width / CGFloat(WorldGrid.columns), height: rect.height / CGFloat(WorldGrid.rows))
        let size = min(cell.width, cell.height) * 0.7
        var path = Path()
        for (column, row) in WorldGrid.land {
            path.addEllipse(in: CGRect(
                x: rect.minX + cell.width * (CGFloat(column) + 0.5) - size / 2,
                y: rect.minY + cell.height * (CGFloat(row) + 0.5) - size / 2,
                width: size, height: size
            ))
        }
        return path
    }
}

private nonisolated struct MapTrip: Shape {
    let points: [TeachMap.Place]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, place) in points.enumerated() {
            let point = MapProjection.point(place, in: rect)
            // A way across the Pacific leaves the map on one side and comes back on the other.
            if index == 0 || abs(place.longitude - points[index - 1].longitude) > 180 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }
}

/// Puts a label above or below a point, moved sideways where it would leave the map.
private nonisolated struct MapLabelLayout: Layout {
    let anchor: CGPoint
    let isAbove: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            let half = subview.sizeThatFits(.unspecified).width / 2
            let x = min(max(anchor.x, half), max(bounds.width - half, half))
            subview.place(
                at: CGPoint(x: bounds.minX + x, y: bounds.minY + anchor.y + (isAbove ? -Spacing.xs : Spacing.xs)),
                anchor: isAbove ? .bottom : .top, proposal: .unspecified
            )
        }
    }
}

#Preview("A long way") {
    TeachMapView(map: TeachPicturePreviewData.distance).stageCard().padding()
}

#Preview("Copies, dark") {
    TeachMapView(map: TeachPicturePreviewData.copies).stageCard().padding()
        .preferredColorScheme(.dark)
}

#Preview("Largest type") {
    TeachMapView(map: TeachPicturePreviewData.distance).stageCard().padding()
        .dynamicTypeSize(.accessibility5)
}
