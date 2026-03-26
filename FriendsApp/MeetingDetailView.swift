import SwiftUI
import SwiftData

// MARK: - Meeting/Event Detail (Edit)

/// Edits a persisted meeting or event, including type, date range, participants, and notes.
struct MeetingDetailView: View {
    @Bindable var meeting: Meeting
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\Friend.lastName), SortDescriptor(\Friend.firstName)]) private var allFriends: [Friend]
    @State private var showingDeleteAlert = false
    @FocusState private var focusedField: Field?

    /// Focus targets for keyboard management inside this screen.
    private enum Field { case note }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                kindSection
                Divider().padding(.horizontal, 20)
                if meeting.kind == .event {
                    eventTitleSection
                    Divider().padding(.horizontal, 20)
                }
                dateSection
                Divider().padding(.horizontal, 20)
                friendsSection
                Divider().padding(.horizontal, 20)
                noteSection
                deleteButton
            }
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(meeting.displayTitle)
        .onChange(of: meeting.startDate) { _, newStart in
            if meeting.endDate < newStart {
                meeting.endDate = newStart
            }
        }
        .onChange(of: meeting.kind) { _, newKind in
            if newKind == .meeting {
                meeting.eventTitle = ""
            }
        }
        .toolbar {
            ToolbarItem(placement: .keyboard) {
                HStack {
                    Spacer()
                    Button(L10n.text("common.done", "Done")) {
                        focusedField = nil
                        Keyboard.dismiss()
                    }
                }
            }
        }
        .alert(L10n.text("meeting.delete.title", "Delete %@?", meeting.kind.title), isPresented: $showingDeleteAlert) {
            Button(L10n.text("common.delete", "Delete"), role: .destructive) {
                modelContext.delete(meeting)
                dismiss()
            }
            Button(L10n.text("common.cancel", "Cancel"), role: .cancel) {}
        } message: {
            Text(L10n.text("common.delete_irreversible", "This action cannot be undone."))
        }
    }

    /// Event title input shown only when the selected type is `.event`.
    private var eventTitleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.text("event.title.label", "Event Title"))
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
            TextField(
                L10n.text("event.title.placeholder", "Event title"),
                text: $meeting.eventTitle
            )
            .font(.title3.weight(.semibold))
            .padding(.horizontal, 20)
            .textInputAutocapitalization(.sentences)
        }
    }

    /// Segmented control section for switching between meeting and event.
    private var kindSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.type", "Type"), icon: "square.grid.2x2")
            Picker(L10n.text("meeting.section.type", "Type"), selection: Binding(
                get: { meeting.kind },
                set: { meeting.kind = $0 }
            )) {
                ForEach(MeetingKind.allCases) { kind in
                    Label(kind.title, systemImage: kind.icon).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
        }
    }

    /// Start/end date-time editing section.
    private var dateSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.start_end", "Start / End"), icon: "calendar")
            DatePicker(L10n.text("meeting.start", "Start"), selection: $meeting.startDate, displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
                .padding(.horizontal, 20)
            DatePicker(L10n.text("meeting.end", "End"), selection: $meeting.endDate, in: meeting.startDate..., displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
                .padding(.horizontal, 20)
        }
    }

    /// Friend selection section for assigning participants.
    private var friendsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.friends", "Friends"), icon: "person.2.fill")
            VStack(spacing: 0) {
                ForEach(allFriends) { friend in
                    let isSelected = meeting.friends.contains {
                        $0.persistentModelID == friend.persistentModelID
                    }
                    Button {
                        withAnimation {
                            if isSelected {
                                meeting.friends.removeAll { $0.persistentModelID == friend.persistentModelID }
                            } else {
                                meeting.friends.append(friend)
                            }
                        }
                    } label: {
                        friendPickerRow(friend, isSelected: isSelected)
                    }
                    if friend.persistentModelID != allFriends.last?.persistentModelID {
                        Divider().padding(.leading, 68)
                    }
                }
            }
        }
    }

    /// Multiline note field section for additional context.
    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.note", "Note"), icon: "note.text")
            TextField(L10n.text("meeting.note.placeholder", "Add a note…"), text: $meeting.note, axis: .vertical)
                .font(.body)
                .lineLimit(4...)
                .focused($focusedField, equals: .note)
                .padding(14)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 20)
        }
    }

    /// Destructive action button for deleting the current entry.
    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteAlert = true
        } label: {
            Label(L10n.text("meeting.delete.button", "Delete %@", meeting.kind.title), systemImage: "trash")
                .font(.body.weight(.medium))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(.horizontal, 20)
    }

    /// Builds a standardized small section label with icon.
    ///
    /// - Parameters:
    ///   - title: Label text.
    ///   - icon: SF Symbol name.
    /// - Returns: Styled label view.
    private func sectionLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
    }

    /// Renders one selectable participant row.
    ///
    /// - Parameters:
    ///   - friend: Friend represented by the row.
    ///   - isSelected: Whether the friend is currently selected.
    /// - Returns: Participant row view.
    private func friendPickerRow(_ friend: Friend, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            AvatarView(name: friend.displayName, size: 36)
            Text(friend.displayName)
                .font(.body)
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isSelected ? Color.accentColor : Color(.tertiaryLabel))
                .font(.title3)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

}

// MARK: - Add Meeting / Event Sheet

/// Creates a new meeting or event and persists it into the model context.
struct AddMeetingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\Friend.lastName), SortDescriptor(\Friend.firstName)]) private var allFriends: [Friend]

    let initialDate: Date
    let defaultKind: MeetingKind

    @State private var startDate: Date
    @State private var endDate: Date
    @State private var eventTitle = ""
    @State private var note = ""
    @State private var selectedFriends: [Friend] = []
    @State private var kind: MeetingKind
    @FocusState private var focusedField: Field?

    /// Focus targets for keyboard management in this sheet.
    private enum Field { case note }

    /// Initializes the sheet with default type and prefilled date range.
    ///
    /// - Parameters:
    ///   - initialDate: Start date used to seed start/end values.
    ///   - defaultKind: Initial entry kind.
    init(initialDate: Date = Date(), defaultKind: MeetingKind = .meeting) {
        self.initialDate = initialDate
        self.defaultKind = defaultKind
        _startDate = State(initialValue: initialDate)
        _endDate = State(initialValue: initialDate.addingTimeInterval(60 * 60))
        _kind = State(initialValue: defaultKind)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    kindSection
                    Divider().padding(.horizontal, 20)
                    if kind == .event {
                        eventTitleSection
                        Divider().padding(.horizontal, 20)
                    }
                    dateSection
                    Divider().padding(.horizontal, 20)
                    friendsSection
                    Divider().padding(.horizontal, 20)
                    noteSection
                }
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(kind == .meeting ? L10n.text("meeting.new.title", "New Meeting") : L10n.text("event.new.title", "New Event"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("common.cancel", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.text("common.save", "Save")) { save() }
                        .fontWeight(.semibold)
                }
                ToolbarItem(placement: .keyboard) {
                    HStack {
                        Spacer()
                        Button(L10n.text("common.done", "Done")) {
                            focusedField = nil
                            Keyboard.dismiss()
                        }
                    }
                }
            }
            .onChange(of: startDate) { _, newStart in
                if endDate < newStart {
                    endDate = newStart
                }
            }
            .onChange(of: kind) { _, newKind in
                if newKind == .meeting {
                    eventTitle = ""
                }
            }
        }
    }

    /// Event title input shown only when the selected kind is `.event`.
    private var eventTitleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.text("event.title.label", "Event Title"))
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
            TextField(
                L10n.text("event.title.placeholder", "Event title"),
                text: $eventTitle
            )
            .font(.title3.weight(.semibold))
            .padding(.horizontal, 20)
            .textInputAutocapitalization(.sentences)
        }
    }

    /// Segmented control for selecting meeting vs event kind.
    private var kindSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.type", "Type"), icon: "square.grid.2x2")
            Picker(L10n.text("meeting.section.type", "Type"), selection: $kind) {
                ForEach(MeetingKind.allCases) { meetingKind in
                    Label(meetingKind.title, systemImage: meetingKind.icon).tag(meetingKind)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
        }
    }

    /// Start/end date-time input fields.
    private var dateSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.start_end", "Start / End"), icon: "calendar")
            DatePicker(L10n.text("meeting.start", "Start"), selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
                .padding(.horizontal, 20)
            DatePicker(L10n.text("meeting.end", "End"), selection: $endDate, in: startDate..., displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
                .padding(.horizontal, 20)
        }
    }

    /// Participant selection list, or an empty hint when no friends exist.
    private var friendsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.friends", "Friends"), icon: "person.2.fill")
            if allFriends.isEmpty {
                Text(L10n.text("meeting.friends.empty", "Add friends first to include them in an event."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
            } else {
                VStack(spacing: 0) {
                    ForEach(allFriends) { friend in
                        let isSelected = selectedFriends.contains {
                            $0.persistentModelID == friend.persistentModelID
                        }
                        Button {
                            withAnimation {
                                if isSelected {
                                    selectedFriends.removeAll {
                                        $0.persistentModelID == friend.persistentModelID
                                    }
                                } else {
                                    selectedFriends.append(friend)
                                }
                            }
                        } label: {
                            friendPickerRow(friend, isSelected: isSelected)
                        }
                        if friend.persistentModelID != allFriends.last?.persistentModelID {
                            Divider().padding(.leading, 68)
                        }
                    }
                }
            }
        }
    }

    /// Optional multiline note entry section.
    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("meeting.section.note", "Note"), icon: "note.text")
            TextField(L10n.text("meeting.note.placeholder", "Add a note…"), text: $note, axis: .vertical)
                .font(.body)
                .lineLimit(4...)
                .focused($focusedField, equals: .note)
                .padding(14)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 20)
        }
    }

    /// Builds a standardized small section label with icon.
    ///
    /// - Parameters:
    ///   - title: Label text.
    ///   - icon: SF Symbol name.
    /// - Returns: Styled label view.
    private func sectionLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
    }

    /// Renders one selectable participant row.
    ///
    /// - Parameters:
    ///   - friend: Friend represented by the row.
    ///   - isSelected: Whether the friend is currently selected.
    /// - Returns: Participant row view.
    private func friendPickerRow(_ friend: Friend, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            AvatarView(name: friend.displayName, size: 36)
            Text(friend.displayName)
                .font(.body)
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isSelected ? Color.accentColor : Color(.tertiaryLabel))
                .font(.title3)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    /// Persists a new entry and dismisses the sheet.
    ///
    /// - Note: End date is normalized to be at least the selected start date.
    private func save() {
        modelContext.insert(
            Meeting(
                eventTitle: kind == .event ? eventTitle.trimmingCharacters(in: .whitespacesAndNewlines) : "",
                startDate: startDate,
                endDate: max(endDate, startDate),
                note: note,
                kind: kind,
                friends: selectedFriends
            )
        )
        dismiss()
    }
}
