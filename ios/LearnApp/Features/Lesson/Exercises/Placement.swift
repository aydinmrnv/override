import SwiftUI

/// Says where a tapped part, word or step went, the same way in every exercise that has a bank
/// or pool. The tapped chip leaves the bank for VoiceOver, so without this nothing says so.
enum Placement {
    static func placedMessage(_ part: String, in place: String) -> String {
        String(localized: "\(part) placed in \(place)", comment: "VoiceOver: a part, word or step was put somewhere, such as 'Cache placed in Check first'.")
    }

    static func removedMessage(_ part: String) -> String {
        String(localized: "\(part) taken out", comment: "VoiceOver: a placed part, word or step went back to the bank.")
    }

    @MainActor static func announce(_ message: String) {
        // High priority, so reading the next chip, which gets focus now, can't cut it off.
        var announcement = AttributedString(message)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    /// The chip that gets VoiceOver focus once `index` is placed: the next one still in the bank,
    /// starting over at the front. Nil when the bank is empty.
    static func nextUnplaced(after index: Int, count: Int, isPlaced: (Int) -> Bool) -> Int? {
        guard count > 0 else { return nil }
        return (1...count).map { (index + $0) % count }.first { !isPlaced($0) }
    }
}
