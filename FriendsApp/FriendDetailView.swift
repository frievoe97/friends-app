import SwiftUI
import SwiftData

// MARK: - Detail / Edit

/// Displays and edits a single friend profile, including history, notes, tags, and gift ideas.
struct FriendDetailView: View {
    @Bindable var friend: Friend
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppTagStore.key) private var definedTagsRaw = "[]"

    @State private var showingDeleteAlert = false
    @State private var showingAddGiftIdea = false
    @State private var editingGiftIdea: GiftIdea?
    @State private var showingBirthdayPicker = false
    @State private var birthdayPickerInitialDate = Date()
    @State private var isContactEditing = false
    @FocusState private var focusedField: Field?

    /// Focus targets for keyboard navigation in editable name fields.
    private enum Field {
        case firstName, lastName, nickname
    }

    /// Decoded globally defined tag options available for selection.
    private var definedTags: [String] {
        AppTagStore.decode(definedTagsRaw)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header
                Divider().padding(.horizontal, 20)
                birthdaySection
                tagsSection
                listEditorSection(title: L10n.text("friend.section.hobbies", "Hobbies"), icon: "figure.walk", items: $friend.hobbies, placeholder: L10n.text("friend.placeholder.add_hobby", "Add hobby…"))
                listEditorSection(title: L10n.text("friend.section.food", "Food"), icon: "fork.knife", items: $friend.foods, placeholder: L10n.text("friend.placeholder.add_food", "Add food…"))
                listEditorSection(title: L10n.text("friend.section.music", "Music"), icon: "music.note", items: $friend.musics, placeholder: L10n.text("friend.placeholder.add_music", "Add music…"))
                listEditorSection(title: L10n.text("friend.section.movies_series", "Movies / Series"), icon: "film.fill", items: $friend.moviesSeries, placeholder: L10n.text("friend.placeholder.add_movie_series", "Add movie or series…"))
                listEditorSection(title: L10n.text("friend.section.notes", "Notes"), icon: "note.text", items: $friend.notes, placeholder: L10n.text("friend.placeholder.add_note", "Add note…"))
                meetingsHistorySection
                giftIdeasSection
                deleteButton
            }
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink(destination: FriendSettingsView(friend: friend)) {
                    Image(systemName: "gearshape")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(isContactEditing ? L10n.text("common.done", "Done") : L10n.text("common.edit", "Edit")) {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isContactEditing.toggle()
                        if !isContactEditing {
                            focusedField = nil
                        }
                    }
                }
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
        .sheet(isPresented: $showingAddGiftIdea) {
            AddGiftIdeaSheet { title, note in
                addGiftIdea(title: title, note: note)
            }
        }
        .sheet(isPresented: $showingBirthdayPicker) {
            BirthdayPickerSheet(
                title: L10n.text("friend.section.birthday", "Birthday"),
                initialDate: birthdayPickerInitialDate,
                onSave: { selectedDate in
                    friend.birthday = selectedDate
                }
            )
        }
        .sheet(isPresented: Binding(
            get: { editingGiftIdea != nil },
            set: { isPresented in
                if !isPresented { editingGiftIdea = nil }
            }
        )) {
            if let idea = editingGiftIdea {
                EditGiftIdeaSheet(idea: idea)
            }
        }
        .alert(L10n.text("friend.delete.title", "Delete %@?", friend.displayName), isPresented: $showingDeleteAlert) {
            Button(L10n.text("common.delete", "Delete"), role: .destructive) {
                DataMaintenance.pruneMeetingsAfterRemoving(friend: friend, in: modelContext)
                modelContext.delete(friend)
                dismiss()
            }
            Button(L10n.text("common.cancel", "Cancel"), role: .cancel) {}
        } message: {
            Text(L10n.text("common.delete_irreversible", "This action cannot be undone."))
        }
    }

    /// Header area containing avatar, editable name fields, and nickname.
    private var header: some View {
        VStack(spacing: 14) {
            AvatarView(name: friend.displayName, size: 88)
                .animation(.spring(response: 0.4), value: friend.displayName)
                .padding(.top, 16)

            HStack(spacing: 8) {
                TextField(
                    "",
                    text: $friend.firstName,
                    prompt: focusedField == .firstName ? nil : Text(L10n.text("friend.first_name", "First Name"))
                )
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
                    .focused($focusedField, equals: .firstName)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .lastName }
                    .disabled(!isContactEditing)
                    .frame(width: 120, alignment: .trailing)
                TextField(
                    "",
                    text: $friend.lastName,
                    prompt: focusedField == .lastName ? nil : Text(L10n.text("friend.last_name", "Last Name"))
                )
                    .multilineTextAlignment(.leading)
                    .textInputAutocapitalization(.words)
                    .focused($focusedField, equals: .lastName)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .nickname }
                    .disabled(!isContactEditing)
                    .frame(width: 140, alignment: .leading)
            }
            .font(.title3.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 20)

            TextField(L10n.text("friend.nickname", "Nickname"), text: $friend.nickname)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .focused($focusedField, equals: .nickname)
                .submitLabel(.done)
                .onSubmit { focusedField = nil }
                .padding(.horizontal, 20)
        }
    }

    /// Birthday display/edit section with wheel picker sheet integration.
    private var birthdaySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("friend.section.birthday", "Birthday"), icon: "birthday.cake.fill")
            HStack {
                if friend.birthday != nil {
                    if isContactEditing {
                        Button {
                            birthdayPickerInitialDate = friend.birthday ?? Date()
                            showingBirthdayPicker = true
                        } label: {
                            Text((friend.birthday ?? Date()).formatted(date: .long, time: .omitted))
                                .font(.body)
                                .foregroundStyle(.primary)
                        }
                        Spacer()
                        Button { friend.birthday = nil } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                                .font(.title3)
                        }
                    } else {
                        Text((friend.birthday ?? Date()).formatted(date: .long, time: .omitted))
                            .font(.body)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    if isContactEditing {
                        Button {
                            birthdayPickerInitialDate = Date()
                            showingBirthdayPicker = true
                        } label: {
                            Label(L10n.text("friend.add_birthday", "Add Birthday"), systemImage: "plus.circle")
                                .font(.subheadline)
                        }
                    } else {
                        Text(L10n.text("friend.no_birthday", "No birthday set"))
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    /// Tag selection section bound to globally configured tags.
    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("friend.section.tags", "Tags"), icon: "tag.fill")

            if definedTags.isEmpty {
                Text(L10n.text("friend.tags.empty_hint", "Define tags first in Settings."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(definedTags, id: \.self) { tag in
                        let isSelected = friend.tags.contains(tag)
                        Button {
                            withAnimation(.spring(response: 0.3)) {
                                toggleTag(tag)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                                Text(tag)
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.15) : Color(.tertiarySystemFill),
                                in: Capsule()
                            )
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.primary)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    /// Reverse-chronological history of meetings and events linked to this friend.
    private var meetingsHistorySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("friend.section.history", "Meeting / Event History"), icon: "clock.arrow.circlepath")
            let sorted = friend.meetings.sorted { $0.startDate > $1.startDate }
            if sorted.isEmpty {
                Text(L10n.text("friend.history.empty", "No meetings or events yet. Add one in the Calendar tab."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
            } else {
                VStack(spacing: 0) {
                    ForEach(sorted) { meeting in
                        NavigationLink(destination: MeetingDetailView(meeting: meeting)) {
                            HStack(spacing: 12) {
                                Image(systemName: meeting.kind == .meeting ? "person.2.fill" : "flag.fill")
                                    .font(.title2)
                                    .foregroundStyle(meeting.kind == .meeting ? Color.accentColor : Color.orange)
                                    .frame(width: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(meeting.displayTitle)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text("\(meeting.startDate.formatted(date: .abbreviated, time: .shortened)) - \(meeting.endDate.formatted(date: .omitted, time: .shortened))")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    if meeting.kind == .event && !meeting.eventTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        Text(meeting.kind.title)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    if !meeting.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        Text(meeting.note)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if meeting.persistentModelID != sorted.last?.persistentModelID {
                            Divider().padding(.leading, 62)
                        }
                    }
                }
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 20)
            }
        }
    }

    /// Gift ideas list with completion toggle, edit, add, and delete actions.
    private var giftIdeasSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionLabel(L10n.text("friend.section.gift_ideas", "Gift Ideas"), icon: "gift.fill")
                Spacer()
                Button {
                    showingAddGiftIdea = true
                } label: {
                    Label(L10n.text("common.add", "Add"), systemImage: "plus.circle")
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.trailing, 20)
            }

            let sorted = friend.giftIdeas.sorted { $0.createdAt < $1.createdAt }
            if sorted.isEmpty {
                Text(L10n.text("friend.gifts.empty", "No gift ideas yet."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
            } else {
                VStack(spacing: 0) {
                    ForEach(sorted) { idea in
                        HStack(spacing: 12) {
                            Button {
                                withAnimation(.spring(response: 0.3)) {
                                    idea.isGifted.toggle()
                                }
                            } label: {
                                Image(systemName: idea.isGifted ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(idea.isGifted ? Color.accentColor : Color(.tertiaryLabel))
                                    .font(.title3)
                                    .frame(width: 22)
                            }
                            .buttonStyle(.plain)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(idea.title)
                                    .font(.body)
                                    .strikethrough(idea.isGifted)
                                    .foregroundStyle(idea.isGifted ? .secondary : .primary)
                                    .multilineTextAlignment(.leading)
                                if !idea.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text(idea.note)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer()
                            Button {
                                withAnimation {
                                    modelContext.delete(idea)
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.title3)
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            editingGiftIdea = idea
                        }
                        if idea.persistentModelID != sorted.last?.persistentModelID {
                            Divider().padding(.leading, 48)
                        }
                    }
                }
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 20)
            }
        }
    }

    /// Destructive action button used to delete the current friend.
    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteAlert = true
        } label: {
            Label(L10n.text("friend.delete.button", "Delete Friend"), systemImage: "trash")
                .font(.body.weight(.medium))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(.horizontal, 20)
    }

    /// Wraps the reusable list editor in a section title row.
    ///
    /// - Parameters:
    ///   - title: Section title text.
    ///   - icon: SF Symbol name shown next to the title.
    ///   - items: Bound list to edit.
    ///   - placeholder: Placeholder for add input.
    /// - Returns: A configured section view.
    private func listEditorSection(
        title: String,
        icon: String,
        items: Binding<[String]>,
        placeholder: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(title, icon: icon)
            StringListEditor(placeholder: placeholder, items: items)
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

    /// Adds or removes a tag from the friend and keeps selected tags sorted.
    ///
    /// - Parameter tag: Tag to toggle.
    private func toggleTag(_ tag: String) {
        if friend.tags.contains(tag) {
            friend.tags.removeAll { $0 == tag }
        } else {
            friend.tags.append(tag)
            friend.tags.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        }
    }

    /// Creates and links a new gift idea when the provided title is non-empty.
    ///
    /// - Parameters:
    ///   - title: Gift idea title.
    ///   - note: Optional free-text note.
    private func addGiftIdea(title: String, note: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let idea = GiftIdea(title: trimmed, note: note.trimmingCharacters(in: .whitespacesAndNewlines))
        modelContext.insert(idea)
        friend.giftIdeas.append(idea)
    }

}

// MARK: - Add Friend Sheet

/// Modal flow for creating a new friend with optional profile details.
struct AddFriendView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppTagStore.key) private var definedTagsRaw = "[]"

    @State private var firstName = ""
    @State private var lastName = ""
    @State private var nickname = ""
    @State private var tags: [String] = []
    @State private var hobbies: [String] = []
    @State private var foods: [String] = []
    @State private var musics: [String] = []
    @State private var moviesSeries: [String] = []
    @State private var notes: [String] = []
    @State private var birthday: Date? = nil
    @State private var showingBirthdayPicker = false
    @State private var birthdayPickerInitialDate = Date()

    @FocusState private var focusedField: Field?

    /// Focus targets for keyboard navigation while creating a friend.
    private enum Field {
        case firstName, lastName, nickname
    }

    /// Decoded globally defined tags that can be assigned during creation.
    private var definedTags: [String] {
        AppTagStore.decode(definedTagsRaw)
    }

    /// Name preview used by the avatar while typing.
    ///
    /// - Returns: Nickname when available, otherwise first+last name.
    private var displayNameForAvatar: String {
        let nick = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !nick.isEmpty { return nick }
        return [firstName, lastName]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    header
                    Divider().padding(.horizontal, 20)
                    birthdaySection
                    tagsSection
                    listEditorSection(title: L10n.text("friend.section.hobbies", "Hobbies"), icon: "figure.walk", items: $hobbies, placeholder: L10n.text("friend.placeholder.add_hobby", "Add hobby…"))
                    listEditorSection(title: L10n.text("friend.section.food", "Food"), icon: "fork.knife", items: $foods, placeholder: L10n.text("friend.placeholder.add_food", "Add food…"))
                    listEditorSection(title: L10n.text("friend.section.music", "Music"), icon: "music.note", items: $musics, placeholder: L10n.text("friend.placeholder.add_music", "Add music…"))
                    listEditorSection(title: L10n.text("friend.section.movies_series", "Movies / Series"), icon: "film.fill", items: $moviesSeries, placeholder: L10n.text("friend.placeholder.add_movie_series", "Add movie or series…"))
                    listEditorSection(title: L10n.text("friend.section.notes", "Notes"), icon: "note.text", items: $notes, placeholder: L10n.text("friend.placeholder.add_note", "Add note…"))
                }
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L10n.text("friend.new.title", "New Friend"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("common.cancel", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.text("common.add", "Add")) { save() }
                        .fontWeight(.semibold)
                        .disabled(firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  && lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
            .sheet(isPresented: $showingBirthdayPicker) {
                BirthdayPickerSheet(
                    title: L10n.text("friend.section.birthday", "Birthday"),
                    initialDate: birthdayPickerInitialDate,
                    onSave: { selectedDate in
                        birthday = selectedDate
                    }
                )
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    focusedField = .firstName
                }
            }
        }
    }

    /// Header area for entering name and nickname with live avatar preview.
    private var header: some View {
        VStack(spacing: 14) {
            AvatarView(name: displayNameForAvatar, size: 88)
                .animation(.spring(response: 0.4), value: displayNameForAvatar)
                .padding(.top, 16)

            HStack(spacing: 8) {
                TextField(
                    "",
                    text: $firstName,
                    prompt: focusedField == .firstName ? nil : Text(L10n.text("friend.first_name", "First Name"))
                )
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
                    .focused($focusedField, equals: .firstName)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .lastName }
                    .frame(width: 120, alignment: .trailing)
                TextField(
                    "",
                    text: $lastName,
                    prompt: focusedField == .lastName ? nil : Text(L10n.text("friend.last_name", "Last Name"))
                )
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .textInputAutocapitalization(.words)
                    .focused($focusedField, equals: .lastName)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .nickname }
                    .frame(width: 140, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 20)

            TextField(L10n.text("friend.nickname", "Nickname"), text: $nickname)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .focused($focusedField, equals: .nickname)
                .submitLabel(.done)
                .onSubmit { focusedField = nil }
                .padding(.horizontal, 20)
        }
    }

    /// Birthday input section for optional date assignment.
    private var birthdaySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("friend.section.birthday", "Birthday"), icon: "birthday.cake.fill")
            HStack {
                if birthday != nil {
                    Button {
                        birthdayPickerInitialDate = birthday ?? Date()
                        showingBirthdayPicker = true
                    } label: {
                        Text((birthday ?? Date()).formatted(date: .long, time: .omitted))
                            .font(.body)
                            .foregroundStyle(.primary)
                    }
                    Spacer()
                    Button { birthday = nil } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .font(.title3)
                    }
                } else {
                    Button {
                        birthdayPickerInitialDate = Date()
                        showingBirthdayPicker = true
                    } label: {
                        Label(L10n.text("friend.add_birthday", "Add Birthday"), systemImage: "plus.circle")
                            .font(.subheadline)
                    }
                    Spacer()
                }
            }
            .padding(.horizontal, 20)
        }
    }

    /// Tag selection section using globally defined tag options.
    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(L10n.text("friend.section.tags", "Tags"), icon: "tag.fill")
            if definedTags.isEmpty {
                Text(L10n.text("friend.tags.empty_hint", "Define tags first in Settings."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(definedTags, id: \.self) { tag in
                        let isSelected = tags.contains(tag)
                        Button {
                            withAnimation(.spring(response: 0.3)) {
                                toggleTag(tag)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                                Text(tag)
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.15) : Color(.tertiarySystemFill),
                                in: Capsule()
                            )
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.primary)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    /// Wraps the reusable list editor in a titled section block.
    ///
    /// - Parameters:
    ///   - title: Section title.
    ///   - icon: SF Symbol name.
    ///   - items: Bound editable list.
    ///   - placeholder: Add-field placeholder text.
    /// - Returns: A section containing `StringListEditor`.
    private func listEditorSection(
        title: String,
        icon: String,
        items: Binding<[String]>,
        placeholder: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel(title, icon: icon)
            StringListEditor(placeholder: placeholder, items: items)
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

    /// Adds or removes a tag in the local creation draft.
    ///
    /// - Parameter tag: Tag to toggle.
    private func toggleTag(_ tag: String) {
        if tags.contains(tag) {
            tags.removeAll { $0 == tag }
        } else {
            tags.append(tag)
            tags.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        }
    }

    /// Validates and persists a new friend into the model context.
    ///
    /// - Note: Empty first+last name input is ignored and will not create a record.
    private func save() {
        let trimmedFirstName = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLastName = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedFirstName.isEmpty || !trimmedLastName.isEmpty else { return }

        modelContext.insert(
            Friend(
                firstName: trimmedFirstName,
                lastName: trimmedLastName,
                nickname: nickname.trimmingCharacters(in: .whitespacesAndNewlines),
                tags: tags,
                notes: notes,
                hobbies: hobbies,
                foods: foods,
                musics: musics,
                moviesSeries: moviesSeries,
                birthday: birthday
            )
        )
        dismiss()
    }
}

/// Sheet containing a wheel-style birthday picker with cancel/save actions.
private struct BirthdayPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedDate: Date

    let title: String
    let onSave: (Date) -> Void

    /// Initializes the picker with a seed date and save callback.
    ///
    /// - Parameters:
    ///   - title: Navigation title for the sheet.
    ///   - initialDate: Initially selected date.
    ///   - onSave: Callback executed when the user confirms the date.
    init(
        title: String,
        initialDate: Date,
        onSave: @escaping (Date) -> Void
    ) {
        self.title = title
        self.onSave = onSave
        _selectedDate = State(initialValue: initialDate)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                DatePicker("", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("common.cancel", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.text("common.save", "Save")) {
                        onSave(selectedDate)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.height(360)])
    }
}

/// Sheet for editing an existing gift idea in place.
private struct EditGiftIdeaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var idea: GiftIdea

    var body: some View {
        NavigationStack {
            Form {
                TextField(L10n.text("gift.name", "Name"), text: $idea.title)
                TextField(L10n.text("gift.note", "Note"), text: $idea.note, axis: .vertical)
                    .lineLimit(4...)
                Toggle(L10n.text("gift.already_gifted", "Already gifted"), isOn: $idea.isGifted)
            }
            .navigationTitle(L10n.text("gift.edit.title", "Edit Gift Idea"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("common.close", "Close")) { dismiss() }
                }
            }
        }
    }
}

// MARK: - Gift Idea Sheet

/// Sheet for creating a new gift idea.
private struct AddGiftIdeaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var note = ""

    let onSave: (String, String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField(L10n.text("gift.name", "Name"), text: $title)
                TextField(L10n.text("gift.note", "Note"), text: $note, axis: .vertical)
                    .lineLimit(4...)
            }
            .navigationTitle(L10n.text("gift.new.title", "New Gift Idea"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("common.cancel", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.text("common.save", "Save")) {
                        onSave(title, note)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
