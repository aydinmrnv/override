import SwiftUI

/// The ring from the app icon as a progress mark (docs/11-design.md): one part for each lesson,
/// and a dot where the learner is. Decorative: the caller says the progress in words.
public struct ProgressRing: View {
    private let done: Int
    private let total: Int
    private let size: CGFloat
    private let lineWidth: CGFloat
    private let color: Color
    private let dotColor: Color
    private let trackOpacity: Double

    /// Space between two parts, in line widths. The dot fits in it without touching them.
    nonisolated private static let gap: CGFloat = 2.6
    /// The shortest part that still reads as a part, in line widths.
    nonisolated private static let shortestPart: CGFloat = 0.6

    public init(
        done: Int,
        total: Int,
        size: CGFloat = Size.unitRing,
        lineWidth: CGFloat = Size.unitRingLine,
        color: Color = LearnColor.accent,
        dotColor: Color = LearnColor.celebration,
        trackOpacity: Double = Opacity.track
    ) {
        self.total = max(total, 1)
        self.done = min(max(done, 0), max(total, 1))
        self.size = size
        self.lineWidth = lineWidth
        self.color = color
        self.dotColor = dotColor
        self.trackOpacity = trackOpacity
    }

    public var body: some View {
        ZStack {
            ForEach(0..<parts, id: \.self) { part in
                let ends = Self.ends(of: part, parts: parts, circumference: circumference, lineWidth: lineWidth)
                let line = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                Circle()
                    .trim(from: ends.lowerBound, to: ends.upperBound)
                    .stroke(color.opacity(trackOpacity), style: line)
                // Grows along its part when `done` changes with an animation.
                Circle()
                    .trim(from: ends.lowerBound, to: part < doneParts ? ends.upperBound : ends.lowerBound)
                    .stroke(color, style: line)
            }
            .rotationEffect(.degrees(-90))
            if done < total {
                Circle()
                    .fill(dotColor)
                    .frame(width: lineWidth * 1.1, height: lineWidth * 1.1)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(360 * Double(doneParts) / Double(parts)))
            }
        }
        // The line is drawn half outside its circle.
        .padding(lineWidth / 2)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var radius: CGFloat { (size - lineWidth) / 2 }
    private var circumference: CGFloat { 2 * .pi * radius }

    /// A part for each lesson, or fewer when they would be too short to tell apart.
    private var parts: Int { min(total, Self.mostParts(circumference: circumference, lineWidth: lineWidth)) }

    /// Rounds down, so the ring is only full when every lesson is done.
    private var doneParts: Int { done * parts / total }

    nonisolated static func mostParts(circumference: CGFloat, lineWidth: CGFloat) -> Int {
        max(1, Int(circumference / (lineWidth * (gap + shortestPart))))
    }

    /// Where a part starts and ends, as fractions of the circle.
    nonisolated static func ends(of part: Int, parts: Int, circumference: CGFloat, lineWidth: CGFloat) -> ClosedRange<CGFloat> {
        let half = gap * lineWidth / 2 / circumference
        let start = CGFloat(part) / CGFloat(parts) + half
        return start...max(start, CGFloat(part + 1) / CGFloat(parts) - half)
    }
}

private struct ProgressRingPreview: View {
    var body: some View {
        VStack(spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                ForEach([0, 1, 5], id: \.self) { done in
                    ProgressRing(done: done, total: 5, color: LearnColor.textOnHero, dotColor: LearnColor.heroMark)
                }
            }
            .padding(Spacing.sm)
            .background(LearnColor.hero)
            HStack(spacing: Spacing.md) {
                ForEach([0, 3, 6], id: \.self) { done in
                    ProgressRing(done: done, total: 6, size: Size.smallRing, lineWidth: Size.smallRingLine)
                }
            }
        }
        .padding(Spacing.screen)
        .background(LearnColor.background)
    }
}

#Preview("Light") { ProgressRingPreview() }

#Preview("Dark") { ProgressRingPreview().preferredColorScheme(.dark) }
