import DesignSystem
import SwiftUI

/// One file in a Pick the File tree (docs/05-exercise-types.md, Pick the File). Only shows
/// state: whether the file is right is decided by grading.
struct ProjectTreeFileRow: View {
    enum Status: Hashable {
        /// Not selected, not checked.
        case idle
        /// Picked, before checking.
        case selected
        /// A correct file, after checking (picked or not).
        case correct
        /// A wrong pick, after checking.
        case wrong
    }

    let name: String
    let status: Status
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Image(systemName: "doc")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
                    .accessibilityHidden(true)
                Text(verbatim: name)
                    .font(LearnFont.code)
                    .foregroundStyle(LearnColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(LearnFont.headline)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs)
            .frame(minHeight: Size.minTouchTarget)
            .background(background, in: shape)
            .overlay { shape.strokeBorder(tint, lineWidth: borderWidth) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: status)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
    }

    private var tint: Color {
        switch status {
        case .idle: LearnColor.border
        case .selected: LearnColor.accent
        case .correct: LearnColor.success
        case .wrong: LearnColor.error
        }
    }

    private var systemImage: String? {
        switch status {
        case .idle: nil
        case .selected: "checkmark.circle"
        case .correct: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        }
    }

    private var background: Color {
        status == .idle ? LearnColor.surfaceElevated : tint.opacity(OptionCardMetrics.tintOpacity)
    }

    private var borderWidth: CGFloat {
        status == .idle ? Size.borderWidth : OptionCardMetrics.emphasisBorderWidth
    }
}

/// A folder label in a Pick the File tree. Not tappable; VoiceOver reads it as a header.
struct ProjectTreeFolderRow: View {
    let name: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Image(systemName: "folder.fill")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
            Text(verbatim: name)
                .font(LearnFont.code.weight(.semibold))
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, Spacing.xxs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(name) folder", comment: "Pick the File: VoiceOver label of a folder in the project tree. The value is the folder name."))
        .accessibilityAddTraits(.isHeader)
    }
}
