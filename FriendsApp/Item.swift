import Foundation
import SwiftData

/// Persisted contact model storing identity, profile details, and related records.
@Model
final class Friend {
    /// The friend's first name.
    var firstName: String
    /// The friend's last name.
    var lastName: String
    /// Optional nickname shown as primary display name when not empty.
    var nickname: String
    /// User-selected tags from the global tag registry.
    var tags: [String]

    /// Free-form note list.
    var notes: [String]
    /// Hobby list.
    var hobbies: [String]
    /// Food preferences list.
    var foods: [String]
    /// Music preferences list.
    var musics: [String]
    /// Movies/series preferences list.
    var moviesSeries: [String]

    /// Optional birthday date, including year when set by the user.
    var birthday: Date?
    /// Creation timestamp.
    var createdAt: Date

    /// Whether the contact should be pinned near the top in list sorting.
    var isFavorite: Bool

    /// Meetings/events associated with this friend.
    @Relationship(deleteRule: .nullify, inverse: \Meeting.friends)
    var meetings: [Meeting] = []

    /// Gift idea entities owned by this friend.
    @Relationship(deleteRule: .cascade, inverse: \GiftIdea.friend)
    var giftIdeas: [GiftIdea] = []

    /// Creates a new friend model.
    ///
    /// - Parameters:
    ///   - firstName: The first name value.
    ///   - lastName: The last name value.
    ///   - nickname: Optional nickname.
    ///   - tags: Initial tag collection.
    ///   - notes: Initial notes.
    ///   - hobbies: Initial hobbies.
    ///   - foods: Initial food items.
    ///   - musics: Initial music items.
    ///   - moviesSeries: Initial movies/series items.
    ///   - birthday: Optional birthday.
    ///   - isFavorite: Pin state in list sorting.
    init(
        firstName: String = "",
        lastName: String = "",
        nickname: String = "",
        tags: [String] = [],
        notes: [String] = [],
        hobbies: [String] = [],
        foods: [String] = [],
        musics: [String] = [],
        moviesSeries: [String] = [],
        birthday: Date? = nil,
        isFavorite: Bool = false
    ) {
        self.firstName = firstName
        self.lastName = lastName
        self.nickname = nickname
        self.tags = tags
        self.notes = notes
        self.hobbies = hobbies
        self.foods = foods
        self.musics = musics
        self.moviesSeries = moviesSeries
        self.birthday = birthday
        self.createdAt = Date()
        self.isFavorite = isFavorite
    }

    /// Returns the trimmed full name built from first and last name.
    ///
    /// - Returns: A space-separated full name or an empty string when both parts are empty.
    var fullName: String {
        [firstName, lastName]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// Returns the preferred display name for UI presentation.
    ///
    /// - Returns: `nickname` when available, else `fullName`, else `"Unbenannt"`.
    var displayName: String {
        let trimmedNickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNickname.isEmpty {
            return trimmedNickname
        }
        let combinedName = fullName
        return combinedName.isEmpty ? "Unbenannt" : combinedName
    }

    /// Returns the sort key used by friend list ordering.
    ///
    /// - Returns: `"lastName firstName"` when possible, otherwise `displayName`.
    var sortName: String {
        let ln = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        let fn = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        if ln.isEmpty && fn.isEmpty {
            return displayName
        }
        return "\(ln) \(fn)"
    }

    /// Returns the most recently added note when available.
    var latestNote: String? {
        notes.last
    }
}
