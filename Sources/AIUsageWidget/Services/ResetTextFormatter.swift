import Foundation

/// Formats quota reset times with the same wording Claude's `/usage` prints,
/// e.g. "resets Dec 2 at 6:30pm (America/Sao_Paulo)", so every provider reads alike.
enum ResetTextFormatter {
    static func resetsText(_ date: Date, timeZone: TimeZone = .current) -> String {
        "resets \(dateText(date, timeZone: timeZone)) (\(timeZone.identifier))"
    }

    /// "Dec 2 at 6:30pm", or "Dec 4 at 11am" when the time falls on the hour.
    static func dateText(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = calendar.component(.minute, from: date) == 0
            ? "MMM d 'at' ha"
            : "MMM d 'at' h:mma"
        return formatter.string(from: date)
            .replacingOccurrences(of: "AM", with: "am")
            .replacingOccurrences(of: "PM", with: "pm")
    }
}
