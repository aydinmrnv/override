import DesignSystem
import Models
import SwiftUI

/// What a box looks like: icon, name, detail, and a stop number, result icon, or (on a filled
/// slot) a mark that a tap takes the part out.
struct DiagramBoxLabel: View {
    let state: DiagramBox

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Image(systemName: state.isEmptySlot ? "plus" : state.kind.systemImage)
                .font(LearnFont.title)
                .foregroundStyle(iconColor)
            Text(verbatim: SoftBreaks.adding(to: state.title))
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = state.detail {
                Text(verbatim: SoftBreaks.adding(to: detail))
                    .font(LearnFont.caption)
                    .foregroundStyle(LearnColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, minHeight: Size.pathNode, maxHeight: .infinity)
        .background(fill, in: shape)
        .background(LearnColor.surfaceElevated, in: shape)
        .overlay {
            shape.strokeBorder(border, style: StrokeStyle(
                lineWidth: state.status == .idle && !state.isRemovable ? Size.borderWidth : OptionCardMetrics.emphasisBorderWidth,
                dash: state.status == .empty ? [Spacing.xs, Spacing.xxs] : []
            ))
        }
        .overlay(alignment: .topTrailing) { cornerIcon.padding(Spacing.xxs) }
        .overlay(alignment: .topLeading) { stopBadge }
        .contentShape(shape)
    }

    /// Hangs over the corner, so a long one such as "1, 4" stays clear of the box's icon.
    @ViewBuilder private var stopBadge: some View {
        if let badge = state.badge {
            Text(verbatim: badge)
                .font(LearnFont.caption.weight(.bold))
                .foregroundStyle(LearnColor.textOnAccent)
                .padding(.horizontal, Spacing.xs)
                .padding(.vertical, Spacing.xxs / 2)
                .background(LearnColor.accent, in: Capsule())
                .offset(x: -Spacing.xs, y: -Spacing.xs)
        }
    }

    @ViewBuilder private var cornerIcon: some View {
        if state.status == .correct || state.status == .incorrect {
            Image(systemName: state.status == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(LearnFont.callout)
                .foregroundStyle(border)
        } else if state.isRemovable {
            Image(systemName: "xmark.circle.fill")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    private var border: Color {
        switch state.status {
        case .idle: state.isRemovable ? LearnColor.accent : LearnColor.border
        case .empty: LearnColor.textTertiary
        case .selected, .visited: LearnColor.accent
        case .correct: LearnColor.success
        case .incorrect: LearnColor.error
        }
    }

    private var fill: Color {
        switch state.status {
        case .idle, .empty: .clear
        case .selected, .visited, .correct, .incorrect: border.opacity(OptionCardMetrics.tintOpacity)
        }
    }

    private var iconColor: Color {
        switch state.status {
        case .idle, .empty: state.isRemovable ? LearnColor.accent : LearnColor.textSecondary
        case .selected, .visited, .correct, .incorrect: border
        }
    }
}

extension Optional where Wrapped == NodeKind {
    /// The SF Symbol for a box. A kind this build doesn't know gets a plain box.
    var systemImage: String {
        switch self?.rawValue {
        case "client": "laptopcomputer.and.iphone"
        case "dns": "signpost.right"
        case "cdn": "globe"
        case "loadBalancer": "arrow.triangle.branch"
        case "gateway": "lock.shield"
        case "server": "server.rack"
        case "worker": "gearshape.2"
        case "cache": "bolt"
        case "database": "cylinder.split.1x2"
        case "replica": "cylinder"
        case "queue": "tray.full"
        case "storage": "externaldrive"
        case "service": "shippingbox"
        case "agent": "sparkles"
        case "tool": "wrench.and.screwdriver"
        case "file": "doc.text"
        case "folder": "folder"
        case "user": "person"
        case "commit": "smallcircle.filled.circle"
        case "key": "key"
        default: "square"
        }
    }
}
