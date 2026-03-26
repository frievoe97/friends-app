import SwiftUI
import SwiftData

// MARK: - Root

/// Hosts the app's root tabs and keeps local notification scheduling in sync with data changes.
struct ContentView: View {
    @Query private var allFriends: [Friend]
    @Query private var allMeetings: [Meeting]

    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("globalNotifyBirthday") private var globalNotifyBirthday = true
    @AppStorage("globalBirthdayReminderDays") private var globalBirthdayReminderDays = 3
    @AppStorage("globalNotifyMeetings") private var globalNotifyMeetings = true
    @AppStorage("globalMeetingReminderDays") private var globalMeetingReminderDays = 1
    @AppStorage("globalNotifyEvents") private var globalNotifyEvents = true
    @AppStorage("globalEventReminderDays") private var globalEventReminderDays = 2
    @AppStorage("globalNotifyLongNoMeeting") private var globalNotifyLongNoMeeting = false
    @AppStorage("globalLongNoMeetingWeeks") private var globalLongNoMeetingWeeks = 4
    @AppStorage("globalNotifyPostMeetingNote") private var globalNotifyPostMeetingNote = true

    /// Builds a stable signature string for all friends to detect scheduling-relevant changes.
    ///
    /// - Returns: A deterministic hash-like string derived from friend fields used by notifications.
    private var friendsSignature: String {
        allFriends.map { friend in
            [
                "\(friend.persistentModelID)",
                friend.firstName,
                friend.lastName,
                friend.nickname,
                "\(friend.birthday?.timeIntervalSince1970 ?? 0)",
                "\(friend.meetings.count)"
            ].joined(separator: "|")
        }
        .joined(separator: "||")
    }

    /// Builds a stable signature string for all meetings/events to detect scheduling-relevant changes.
    ///
    /// - Returns: A deterministic hash-like string derived from meeting fields used by notifications.
    private var meetingsSignature: String {
        allMeetings.map { meeting in
            let friendIDs = meeting.friends.map { "\($0.persistentModelID)" }.joined(separator: ",")
            return [
                "\(meeting.persistentModelID)",
                "\(meeting.startDate.timeIntervalSince1970)",
                "\(meeting.endDate.timeIntervalSince1970)",
                meeting.kindRaw,
                meeting.eventTitle,
                friendIDs
            ].joined(separator: "|")
        }
        .joined(separator: "||")
    }

    /// Materializes persisted app settings into a notification scheduler configuration object.
    ///
    /// - Returns: Notification settings consumed by `NotificationService`.
    private var appNotificationSettings: AppNotificationSettings {
        AppNotificationSettings(
            notificationsEnabled: notificationsEnabled,
            globalNotifyBirthday: globalNotifyBirthday,
            globalBirthdayReminderDays: globalBirthdayReminderDays,
            globalNotifyMeetings: globalNotifyMeetings,
            globalMeetingReminderDays: globalMeetingReminderDays,
            globalNotifyEvents: globalNotifyEvents,
            globalEventReminderDays: globalEventReminderDays,
            globalNotifyLongNoMeeting: globalNotifyLongNoMeeting,
            globalLongNoMeetingWeeks: globalLongNoMeetingWeeks,
            globalNotifyPostMeetingNote: globalNotifyPostMeetingNote
        )
    }

    /// Aggregates settings and data signatures into a single change token.
    ///
    /// - Returns: A combined signature used to trigger full notification rescheduling.
    private var refreshSignature: String {
        [
            "\(globalNotifyBirthday)",
            "\(globalBirthdayReminderDays)",
            "\(globalNotifyMeetings)",
            "\(globalMeetingReminderDays)",
            "\(globalNotifyEvents)",
            "\(globalEventReminderDays)",
            "\(globalNotifyLongNoMeeting)",
            "\(globalLongNoMeetingWeeks)",
            "\(globalNotifyPostMeetingNote)",
            friendsSignature,
            meetingsSignature
        ].joined(separator: "||")
    }

    var body: some View {
        mainTabs
            .task { await refreshNotificationSchedule() }
            .onChange(of: notificationsEnabled) { _, newValue in
                Task {
                    if newValue {
                        _ = await NotificationService.shared.requestAuthorizationIfNeeded()
                        await refreshNotificationSchedule()
                    } else {
                        await NotificationService.shared.clearManagedNotifications()
                    }
                }
            }
            .onChange(of: refreshSignature) { _, _ in
                Task { await refreshNotificationSchedule() }
            }
    }

    /// Renders the root tab view for friends, calendar, and global settings.
    private var mainTabs: some View {
        TabView {
            FriendsListView()
                .tabItem { Label(L10n.text("tab.friends", "Friends"), systemImage: "person.2.fill") }
            CalendarView()
                .tabItem { Label(L10n.text("tab.calendar", "Calendar"), systemImage: "calendar") }
            AppSettingsView()
                .tabItem { Label(L10n.text("tab.settings", "Settings"), systemImage: "gearshape.fill") }
        }
    }

    /// Rebuilds all managed local notifications based on current data and settings.
    private func refreshNotificationSchedule() async {
        await NotificationService.shared.rescheduleAll(
            friends: allFriends,
            meetings: allMeetings,
            settings: appNotificationSettings
        )
    }
}

// MARK: - Friends List

/// Shows the searchable friend list and supports creation/deletion flows.
struct FriendsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\Friend.lastName), SortDescriptor(\Friend.firstName)]) private var friends: [Friend]
    @State private var showingAddFriend = false
    @State private var searchText = ""

    /// Filters and sorts friends for list presentation.
    ///
    /// - Returns: Friends matching the current search text, favorites first, then by sort name.
    var filteredFriends: [Friend] {
        let baseFriends: [Friend]
        if searchText.isEmpty {
            baseFriends = friends
        } else {
            baseFriends = friends.filter { friend in
                friend.firstName.localizedCaseInsensitiveContains(searchText) ||
                friend.lastName.localizedCaseInsensitiveContains(searchText) ||
                friend.nickname.localizedCaseInsensitiveContains(searchText) ||
                friend.tags.contains { $0.localizedCaseInsensitiveContains(searchText) } ||
                friend.hobbies.contains { $0.localizedCaseInsensitiveContains(searchText) } ||
                friend.foods.contains { $0.localizedCaseInsensitiveContains(searchText) } ||
                friend.musics.contains { $0.localizedCaseInsensitiveContains(searchText) } ||
                friend.moviesSeries.contains { $0.localizedCaseInsensitiveContains(searchText) } ||
                friend.notes.contains { $0.localizedCaseInsensitiveContains(searchText) }
            }
        }

        return baseFriends.sorted { lhs, rhs in
            if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite && !rhs.isFavorite }
            return lhs.sortName.localizedCaseInsensitiveCompare(rhs.sortName) == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if friends.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(filteredFriends) { friend in
                            NavigationLink(destination: FriendDetailView(friend: friend)) {
                                FriendRow(friend: friend)
                            }
                        }
                        .onDelete(perform: deleteFriends)
                    }
                    .listStyle(.insetGrouped)
                    .searchable(text: $searchText, prompt: L10n.text("friends.search.placeholder", "Search friends or tags"))
                }
            }
            .navigationTitle(L10n.text("friends.title", "Friends"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingAddFriend = true } label: {
                        Image(systemName: "plus").fontWeight(.semibold)
                    }
                }
            }
            .sheet(isPresented: $showingAddFriend) {
                AddFriendView()
            }
        }
    }

    /// Placeholder content shown when no friends exist yet.
    private var emptyState: some View {
        ContentUnavailableView {
            Label(L10n.text("friends.empty.title", "No Friends Yet"), systemImage: "person.2")
        } description: {
            Text(L10n.text("friends.empty.desc", "Tap + to add your first friend."))
        } actions: {
            Button(L10n.text("friends.empty.action", "Add Friend")) { showingAddFriend = true }
                .buttonStyle(.borderedProminent)
        }
    }

    /// Deletes selected list entries and removes orphaned meetings/events.
    ///
    /// - Parameter offsets: Index positions from the currently visible filtered list.
    private func deleteFriends(offsets: IndexSet) {
        withAnimation {
            for index in offsets.sorted(by: >) {
                let friend = filteredFriends[index]
                DataMaintenance.pruneMeetingsAfterRemoving(friend: friend, in: modelContext)
                modelContext.delete(friend)
            }
        }
    }
}

// MARK: - Friend Row

/// Compact row view used in the friends list.
struct FriendRow: View {
    let friend: Friend
    @AppStorage(AppTagStore.key) private var definedTagsRaw = "[]"

    /// Returns friend tags that still exist in the global tag registry.
    ///
    /// - Returns: Case-insensitive intersection of friend tags and globally defined tags.
    private var activeTags: [String] {
        let allowed = Set(AppTagStore.decode(definedTagsRaw).map { $0.lowercased() })
        return friend.tags.filter { allowed.contains($0.lowercased()) }
    }

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(name: friend.displayName, size: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text(friend.displayName)
                    .font(.body.weight(.medium))
                if !friend.nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !friend.fullName.isEmpty {
                    Text(friend.fullName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !activeTags.isEmpty {
                    inlineTags
                } else if let latestNote = friend.latestNote {
                    Text(latestNote)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// Renders up to three tags inline and collapses the rest into a `+N` indicator.
    private var inlineTags: some View {
        HStack(spacing: 5) {
            ForEach(Array(activeTags.prefix(3)), id: \.self) { tag in
                Text(tag)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color(.quaternarySystemFill), in: Capsule())
                    .lineLimit(1)
            }
            if activeTags.count > 3 {
                Text("+\(activeTags.count - 3)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Friend.self, Meeting.self, GiftIdea.self], inMemory: true)
}
