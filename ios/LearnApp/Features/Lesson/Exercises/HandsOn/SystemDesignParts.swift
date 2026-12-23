import DesignSystem
import Grading
import Models
import SwiftUI

/// Seconds the request rests at each stop.
enum RunPace {
    static var normal: Double {
        #if DEBUG
        // `-UITestRunPace <seconds>` slows the run, so a UI test on a busy machine can see it.
        let slowed = UserDefaults.standard.double(forKey: "UITestRunPace")
        if slowed > 0 { return slowed }
        #endif
        return 1.1
    }

    /// Between one thing the agent does and the next (Drive the Agent).
    static let agentStep = 0.6

    /// Long enough for VoiceOver to finish the stop before the next one.
    static func voiceOver(for text: String) -> Double {
        max(3, Double(text.count) / 12)
    }
}

/// The requirements a design has to meet.
struct FactList: View {
    let facts: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            ForEach(facts, id: \.self) { fact in
                Label {
                    Text(verbatim: fact)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "smallcircle.filled.circle")
                        .foregroundStyle(LearnColor.accent)
                        .accessibilityHidden(true)
                }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textPrimary)
            }
        }
    }
}

/// Trace mode: how many stops are tapped, and a way to take the last one back.
struct TraceBar: View {
    let count: Int
    let total: Int
    let onUndo: () -> Void

    var body: some View {
        HStack {
            Text("Stop \(count) of \(total)")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .monospacedDigit()
            Spacer()
            Button("Undo", action: onUndo)
                .buttonStyle(.learnText(alignment: .trailing))
                .disabled(count == 0)
        }
    }
}

extension SystemDesignPayload {
    /// What stands at a stop: the part the learner put there, or the box itself. An empty place
    /// is named after its job, which reads badly as the one who answers.
    func stopName(_ stop: SystemRunStop, placements: [String: String]) -> String {
        placements[stop.nodeId].flatMap(component(id:))?.label ?? node(id: stop.nodeId)?.label ?? ""
    }
}

/// One stop of a run: which box, whether the request got through, and what happened there.
struct RunStopRow: View {
    let stop: SystemRunStop
    let payload: SystemDesignPayload
    var placements: [String: String] = [:]

    var body: some View {
        Label {
            Text(verbatim: "\(payload.stopName(stop, placements: placements)): \(stop.note)")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: stop.failed ? "xmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(stop.failed ? LearnColor.error : LearnColor.success)
                .accessibilityLabel(stop.failed ? Text("Failed") : Text("Passed"))
        }
        .font(LearnFont.callout)
        .foregroundStyle(LearnColor.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The same content as the row, for the announcement during a run.
    static func spoken(_ stop: SystemRunStop, in payload: SystemDesignPayload, placements: [String: String] = [:]) -> String {
        let status = stop.failed ? String(localized: "Failed") : String(localized: "Passed")
        return "\(payload.stopName(stop, placements: placements)), \(status). \(stop.note)"
    }
}

/// The whole run, once it is over, so there is time to read it.
struct RunLog: View {
    let stops: [SystemRunStop]
    let payload: SystemDesignPayload
    var placements: [String: String] = [:]

    /// Scroll id of the last stop: where a failed run broke.
    static let lastStopId = "run-log-last-stop"

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                if index == stops.count - 1 {
                    RunStopRow(stop: stop, payload: payload, placements: placements).id(Self.lastStopId)
                } else {
                    RunStopRow(stop: stop, payload: payload, placements: placements)
                }
            }
        }
    }
}
