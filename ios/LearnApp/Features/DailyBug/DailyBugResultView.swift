import Brand
import DesignSystem
import Models
import SwiftUI

/// The Daily Catch result (docs/19-screens.md, S36), inside the play cover. In archive mode it
/// shows the reveal only: no percentile, no XP, no share.
struct DailyBugResultView: View {
    let slot: DailyCatchSlot
    let puzzle: DailyCatchPuzzle
    let solved: Bool
    let timeMs: Int?
    /// Nil while waiting for the backend.
    let topPercent: Int?
    let isOffline: Bool
    let isArchive: Bool
    let xpEarned: Int
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            headline
            if !isArchive, solved { percentile }
            reveal
            if !isArchive, solved, xpEarned > 0 {
                Text("+\(xpEarned) XP")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
            }
            VStack(spacing: Spacing.xs) {
                if !isArchive, solved, let timeMs { share(timeMs: timeMs) }
                SecondaryButton("Done", action: onDone)
            }
        }
        .onAppear(perform: announce)
    }

    private var headline: some View {
        Group {
            if solved, let timeMs {
                Text("Caught in \(DailyCatchFormat.time(ms: timeMs))")
            } else {
                Text("Got away this time.")
            }
        }
        .font(LearnFont.largeTitle)
        .foregroundStyle(LearnColor.textPrimary)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var percentile: some View {
        if let topPercent {
            Text("Top \(topPercent)%")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
        } else if isOffline {
            Text("We'll rank you when you're back online.")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
        } else {
            Text("Calculating...")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .redacted(reason: .placeholder)
        }
    }

    @ViewBuilder private var reveal: some View {
        switch puzzle {
        case .hallucination(let item):
            let ids = Set(item.payload.hallucinationSpanIds)
            let claim = item.payload.answer.filter { ids.contains($0.id) }.map(\.text).joined()
            TextPanel(kind: .ai, text: claim.trimmingCharacters(in: .whitespaces), title: Text("Made up"))
            TextPanel(kind: .source, text: item.payload.source.joinedText)
        case .prompt(let item):
            let p = item.payload
            if p.options.indices.contains(p.answerIndex) {
                TextPanel(kind: .prompt, text: p.options[p.answerIndex], title: Text("The better prompt"))
            }
            if let output = p.recordedOutputs?.first(where: { $0.option == p.answerIndex }) {
                TextPanel(kind: .ai, text: output.text, title: Text("What this prompt got"))
            }
        }
        Text(verbatim: puzzle.explanation)
            .font(LearnFont.body)
            .foregroundStyle(LearnColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        ForEach(puzzle.basedOn, id: \.url) { source in
            Link(destination: source.url) {
                Text("Based on: \(source.label)")
                    .font(LearnFont.footnote)
                    .frame(minHeight: Size.minTouchTarget, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func share(timeMs: Int) -> some View {
        let text = DailyCatchShare.text(number: slot.number, timeMs: timeMs, topPercent: topPercent, url: DailyCatchShare.url)
        let card = DailyBugShareCard(number: slot.number, timeMs: timeMs, topPercent: topPercent)
        if let image = card.image() {
            ShareLink(item: image, message: Text(verbatim: text), preview: SharePreview(Text(verbatim: text), image: image)) {
                Label("Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        } else {
            ShareLink(item: text) {
                Label("Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func announce() {
        let message: String
        if solved, let timeMs {
            let seconds = timeMs / 1_000
            message = topPercent.map { "Caught in \(seconds) seconds. Top \($0) percent." } ?? "Caught in \(seconds) seconds."
        } else {
            message = String(localized: "Got away this time.")
        }
        AccessibilityNotification.Announcement(message).post()
    }
}

#Preview("Solved") {
    ScrollView {
        DailyBugResultView(
            slot: DailyCatchSlot(day: LocalDay(year: 2026, month: 12, day: 18), number: 18, kind: .hallucination, itemId: "x"),
            puzzle: .hallucination(PromptingPreviewData.spotHallucination),
            solved: true, timeMs: 14_000, topPercent: 12, isOffline: false, isArchive: false, xpEarned: 20
        ) {}
        .padding(Spacing.screen)
    }
    .background(LearnColor.background)
}

#Preview("Missed, dark, largest type") {
    ScrollView {
        DailyBugResultView(
            slot: DailyCatchSlot(day: LocalDay(year: 2026, month: 12, day: 18), number: 18, kind: .hallucination, itemId: "x"),
            puzzle: .hallucination(PromptingPreviewData.spotHallucination),
            solved: false, timeMs: nil, topPercent: nil, isOffline: true, isArchive: false, xpEarned: 0
        ) {}
        .padding(Spacing.screen)
    }
    .background(LearnColor.background)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}
