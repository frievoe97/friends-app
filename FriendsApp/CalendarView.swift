import SwiftUI
import SwiftData

/// Controls whether the calendar screen shows the month grid or the upcoming list.
private enum CalendarDisplayMode: String, CaseIterable, Identifiable {
    case calendar
    case upcoming

    /// Stable identifier for segmented control and `ForEach` usage.
    var id: String { rawValue }

    /// Localized title shown in the display mode picker.
    var title: String {
        switch self {
        case .calendar: return L10n.text("calendar.mode.calendar", "Calendar")
        case .upcoming: return L10n.text("calendar.mode.upcoming", "Upcoming")
        }
    }
}

/// Presents calendar-based and list-based timeline browsing for meetings, events, and birthdays.
struct CalendarView: View {
    @AppStorage("showBirthdaysOnCalendar") private var showBirthdaysOnCalendar = true
    @Query private var meetings: [Meeting]
    @Query(sort: [SortDescriptor(\Friend.lastName), SortDescriptor(\Friend.firstName)]) private var friends: [Friend]

    @State private var displayedMonth: Date = {
        let comps = Calendar.current.dateComponents([.year, .month], from: Date())
        return Calendar.current.date(from: comps) ?? Date()
    }()
    @State private var selectedDate: Date = Date()
    @State private var showingAddMeeting = false
    @State private var showingAddEvent = false
    @State private var displayMode: CalendarDisplayMode = .calendar

    private let cal = Calendar.current
    private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                modePicker
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                Group {
                    switch displayMode {
                    case .calendar:
                        calendarBody
                    case .upcoming:
                        upcomingList
                    }
                }
            }
            .navigationTitle(L10n.text("calendar.title", "Calendar"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showingAddMeeting = true
                        } label: {
                            Label(L10n.text("meeting.new.title", "New Meeting"), systemImage: "person.2.fill")
                        }
                        Button {
                            showingAddEvent = true
                        } label: {
                            Label(L10n.text("event.new.title", "New Event"), systemImage: "flag.fill")
                        }
                    } label: {
                        Image(systemName: "plus").fontWeight(.semibold)
                    }
                }
            }
            .sheet(isPresented: $showingAddMeeting) {
                AddMeetingView(initialDate: selectedDate, defaultKind: .meeting)
            }
            .sheet(isPresented: $showingAddEvent) {
                AddMeetingView(initialDate: selectedDate, defaultKind: .event)
            }
            .onChange(of: displayedMonth) { _, newMonth in
                if cal.isDate(newMonth, equalTo: Date(), toGranularity: .month) {
                    selectedDate = Date()
                } else {
                    let comps = cal.dateComponents([.year, .month], from: newMonth)
                    selectedDate = cal.date(from: comps) ?? newMonth
                }
            }
        }
    }

    /// Segmented control used to switch between month calendar and upcoming list.
    private var modePicker: some View {
        Picker(L10n.text("calendar.mode.view", "View"), selection: $displayMode) {
            ForEach(CalendarDisplayMode.allCases) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .transaction { txn in
            txn.animation = nil
        }
    }

    /// Full month calendar layout including month navigation and selected-day details.
    private var calendarBody: some View {
        ScrollView {
            VStack(spacing: 0) {
                monthNavigation
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                weekdayHeader
                    .padding(.horizontal, 8)

                monthGrid
                    .padding(.horizontal, 8)
                    .padding(.bottom, 20)

                Divider()

                dayEventsList
                    .padding(.top, 16)
            }
        }
    }

    /// Header row with previous/next month navigation and current month label.
    private var monthNavigation: some View {
        HStack {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    displayedMonth = cal.date(byAdding: .month, value: -1, to: displayedMonth) ?? displayedMonth
                }
            } label: {
                Image(systemName: "chevron.left")
                    .fontWeight(.semibold)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }

            Spacer()

            Text(displayedMonth, format: .dateTime.year().month(.wide))
                .font(.title3.weight(.semibold))

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    displayedMonth = cal.date(byAdding: .month, value: 1, to: displayedMonth) ?? displayedMonth
                }
            } label: {
                Image(systemName: "chevron.right")
                    .fontWeight(.semibold)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    /// Weekday initials row aligned to the current locale's first weekday.
    private var weekdayHeader: some View {
        LazyVGrid(columns: gridColumns, spacing: 0) {
            ForEach(Array(orderedWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
            }
        }
    }

    /// Returns weekday symbols rotated to match `Calendar.firstWeekday`.
    ///
    /// - Returns: Ordered short weekday symbols for the calendar header.
    private var orderedWeekdaySymbols: [String] {
        let symbols = cal.veryShortWeekdaySymbols
        let offset = cal.firstWeekday - 1
        return Array(symbols[offset...]) + Array(symbols[..<offset])
    }

    /// Grid of days for the displayed month with visual state indicators.
    private var monthGrid: some View {
        LazyVGrid(columns: gridColumns, spacing: 2) {
            ForEach(Array(daysInMonth.enumerated()), id: \.offset) { _, date in
                if let date {
                    DayCell(
                        date: date,
                        isSelected: cal.isDate(date, inSameDayAs: selectedDate),
                        isToday: cal.isDateInToday(date),
                        hasMeeting: !entriesOn(date).isEmpty,
                        hasBirthday: showBirthdaysOnCalendar && !birthdaysOn(date).isEmpty
                    )
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedDate = date
                        }
                    }
                } else {
                    Color.clear.frame(height: 46)
                }
            }
        }
    }

    /// Detail list for birthdays and entries on the currently selected day.
    private var dayEventsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(selectedDate, format: .dateTime.weekday(.wide).day().month(.wide).year())
                .font(.headline)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)

            let dayBirthdays = showBirthdaysOnCalendar ? birthdaysOn(selectedDate) : []
            let dayEntries = entriesOn(selectedDate)

            if dayBirthdays.isEmpty && dayEntries.isEmpty {
                Text(L10n.text("calendar.day.empty", "No events"))
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 32)
            } else {
                ForEach(dayBirthdays) { friend in
                    BirthdayEventRow(friend: friend,
                                     displayYear: cal.component(.year, from: selectedDate))
                    Divider().padding(.leading, 68)
                }
                ForEach(dayEntries) { entry in
                    NavigationLink(destination: MeetingDetailView(meeting: entry)) {
                        MeetingEventRow(meeting: entry)
                    }
                    .buttonStyle(.plain)
                    if entry.persistentModelID != dayEntries.last?.persistentModelID {
                        Divider().padding(.leading, 68)
                    }
                }
            }
        }
        .padding(.bottom, 40)
    }

    /// Chronological list view containing upcoming birthdays and timeline entries.
    private var upcomingList: some View {
        let upcomingItems = upcomingEvents()
        return ScrollView {
            VStack(spacing: 8) {
                if upcomingItems.isEmpty {
                    Text(L10n.text("calendar.upcoming.empty", "No upcoming events."))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 20)
                } else {
                    ForEach(upcomingItems) { item in
                        switch item.kind {
                        case .birthday(let friend):
                            NavigationLink(destination: FriendDetailView(friend: friend)) {
                                UpcomingRow(
                                    icon: "birthday.cake.fill",
                                    iconColor: .pink,
                                    title: L10n.text("calendar.birthday.title", "%@ Birthday", friend.displayName),
                                    subtitle: item.subtitle,
                                    date: item.date
                                )
                            }
                            .buttonStyle(.plain)
                        case .entry(let meeting):
                            NavigationLink(destination: MeetingDetailView(meeting: meeting)) {
                                UpcomingRow(
                                    icon: meeting.kind == .meeting ? "person.2.fill" : "flag.fill",
                                    iconColor: meeting.kind == .meeting ? .accentColor : .orange,
                                    title: meeting.displayTitle,
                                    subtitle: item.subtitle,
                                    date: item.date
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
        }
    }

    /// Computes a month grid model including leading/trailing placeholders.
    ///
    /// - Returns: Optional dates where `nil` values represent empty grid cells.
    private var daysInMonth: [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: displayedMonth),
              let firstDay = cal.date(from: cal.dateComponents([.year, .month], from: displayedMonth))
        else { return [] }

        let firstWeekdayIdx = cal.component(.weekday, from: firstDay) - 1
        let calFirstIdx = cal.firstWeekday - 1
        let offset = (firstWeekdayIdx - calFirstIdx + 7) % 7

        var days: [Date?] = Array(repeating: nil, count: offset)
        for day in 0..<range.count {
            days.append(cal.date(byAdding: .day, value: day, to: firstDay))
        }
        while days.count % 7 != 0 { days.append(nil) }
        return days
    }

    /// Returns timeline entries occurring on a given calendar day.
    ///
    /// - Parameter date: Day to inspect.
    /// - Returns: Entries sorted by start time ascending.
    private func entriesOn(_ date: Date) -> [Meeting] {
        meetings
            .filter { cal.isDate($0.startDate, inSameDayAs: date) }
            .sorted { $0.startDate < $1.startDate }
    }

    /// Returns friends whose birthday month/day matches a given date.
    ///
    /// - Parameter date: Day used for month/day comparison.
    /// - Returns: Friends with matching birthdays.
    private func birthdaysOn(_ date: Date) -> [Friend] {
        friends.filter { friend in
            guard let bday = friend.birthday else { return false }
            return cal.component(.month, from: bday) == cal.component(.month, from: date)
                && cal.component(.day, from: bday) == cal.component(.day, from: date)
        }
    }

    /// Builds a merged list of future birthdays and meeting/event entries.
    ///
    /// - Returns: Upcoming items sorted by date ascending.
    private func upcomingEvents() -> [UpcomingEventItem] {
        let now = Date()
        let startOfToday = cal.startOfDay(for: now)
        var result: [UpcomingEventItem] = []

        if showBirthdaysOnCalendar {
            for friend in friends {
                guard let birthday = friend.birthday else { continue }
                let month = cal.component(.month, from: birthday)
                let day = cal.component(.day, from: birthday)
                let currentYear = cal.component(.year, from: now)

                var nextBirthday = cal.date(from: DateComponents(
                    year: currentYear, month: month, day: day, hour: 9
                ))
                if let candidate = nextBirthday, candidate < startOfToday {
                    nextBirthday = cal.date(from: DateComponents(
                        year: currentYear + 1, month: month, day: day, hour: 9
                    ))
                }
                guard let date = nextBirthday else { continue }
                let ageText: String
                if let birthYear = cal.dateComponents([.year], from: birthday).year {
                    let turns = cal.component(.year, from: date) - birthYear
                    ageText = turns > 0
                        ? L10n.text("calendar.birthday.turns", "Turns %d", turns)
                        : L10n.text("calendar.birthday.simple", "Birthday")
                } else {
                    ageText = L10n.text("calendar.birthday.simple", "Birthday")
                }
                result.append(.init(date: date, kind: .birthday(friend), subtitle: ageText))
            }
        }

        for meeting in meetings where meeting.startDate >= startOfToday {
            let timeRange = "\(meeting.startDate.formatted(date: .omitted, time: .shortened))-\(meeting.endDate.formatted(date: .omitted, time: .shortened))"
            let subtitle: String
            if meeting.friends.isEmpty {
                subtitle = "\(meeting.kind.title) • \(timeRange)"
            } else {
                subtitle = "\(meeting.friends.map(\.displayName).joined(separator: ", ")) • \(timeRange)"
            }
            result.append(.init(date: meeting.startDate, kind: .entry(meeting), subtitle: subtitle))
        }

        return result.sorted { $0.date < $1.date }
    }
}

// MARK: - Models

/// Represents one row item in the upcoming timeline list.
private struct UpcomingEventItem: Identifiable {
    /// Distinguishes birthday entries from persisted meeting/event entries.
    enum ItemKind {
        case birthday(Friend)
        case entry(Meeting)
    }

    let id = UUID()
    let date: Date
    let kind: ItemKind
    let subtitle: String
}

// MARK: - Day Cell

/// Single calendar day cell with selection/today state and dot indicators.
struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasMeeting: Bool
    let hasBirthday: Bool

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                if isSelected {
                    Circle().fill(Color.accentColor).frame(width: 34, height: 34)
                } else if isToday {
                    Circle().fill(Color.accentColor.opacity(0.15)).frame(width: 34, height: 34)
                }
                Text(date, format: .dateTime.day())
                    .font(.callout.weight(isToday ? .bold : .regular))
                    .foregroundStyle(isSelected ? .white : (isToday ? Color.accentColor : .primary))
            }
            HStack(spacing: 3) {
                if hasBirthday { Circle().fill(Color.pink).frame(width: 4, height: 4) }
                if hasMeeting  { Circle().fill(Color.accentColor).frame(width: 4, height: 4) }
            }
            .frame(height: 6)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 46)
    }
}

// MARK: - Event Row: Birthday

/// Row used to display a birthday in the selected-day event list.
struct BirthdayEventRow: View {
    let friend: Friend
    let displayYear: Int

    /// Calculates displayed age for the selected year when birth year exists.
    ///
    /// - Returns: Age value for `displayYear`, or `nil` when birthday is unavailable.
    private var age: Int? {
        guard let bday = friend.birthday else { return nil }
        return displayYear - Calendar.current.component(.year, from: bday)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "birthday.cake.fill")
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.pink.gradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(friend.displayName)
                    .font(.body.weight(.medium))
                if let age, age > 0 {
                    Text(L10n.text("calendar.birthday.turns", "Turns %d", age))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

// MARK: - Event Row: Meeting/Event

/// Row used to display a meeting or event in daily lists.
struct MeetingEventRow: View {
    let meeting: Meeting

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: meeting.kind == .meeting ? "person.2.fill" : "flag.fill")
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background((meeting.kind == .meeting ? Color.accentColor : Color.orange).gradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.kind.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                if meeting.kind == .event {
                    Text(meeting.displayTitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text("\(meeting.startDate.formatted(date: .omitted, time: .shortened)) - \(meeting.endDate.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !meeting.friends.isEmpty {
                    Text(meeting.friends.map(\.displayName).joined(separator: ", "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

// MARK: - Upcoming Row

/// Reusable card row for the upcoming list mode.
private struct UpcomingRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    let date: Date

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(iconColor.gradient, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body.weight(.medium))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Text(date, format: .dateTime.day().month().year())
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
    }
}
