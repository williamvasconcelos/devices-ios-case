import Foundation

/// Input cleanup used by the form validation.
extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
