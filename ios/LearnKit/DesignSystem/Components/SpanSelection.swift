/// Selection rules shared by every tappable span: code lines in `CodeBlock` and
/// sentences or phrases in `TextBlock`. Pure, so it is unit tested.
///
/// Views never decide correctness: grading compares the selected ids to the stored key.
public enum SpanSelection {
    /// Returns the selection after the learner taps `id`.
    ///
    /// Single select: tapping a new span replaces the selection, tapping the selected span clears it.
    /// Multi select: tapping toggles the span.
    public static func toggling<ID: Hashable>(_ id: ID, in selection: Set<ID>, allowsMultiple: Bool) -> Set<ID> {
        if allowsMultiple {
            var result = selection
            if result.contains(id) { result.remove(id) } else { result.insert(id) }
            return result
        }
        return selection == [id] ? [] : [id]
    }
}
