import SwiftUI
import UIKit

/// Utility for forcing first-responder resignation when focus state alone is insufficient.
enum Keyboard {
    /// Attempts to dismiss the currently active keyboard responder.
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - AvatarView

/// Circular avatar that renders deterministic initials and color from a name string.
struct AvatarView: View {
    /// Display name used to derive initials and color.
    let name: String
    /// Avatar diameter in points.
    let size: CGFloat

    private var initials: String {
        let words = name.split(separator: " ").map(String.init)
        let letters = words.prefix(2).compactMap { $0.first }
        return letters.map(String.init).joined().uppercased()
    }

    private var backgroundColor: Color {
        let palette: [Color] = [.red, .orange, .green, .teal, .blue, .indigo, .purple, .pink]
        guard !name.isEmpty else { return .gray }
        let hash = name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return palette[abs(hash) % palette.count]
    }

    var body: some View {
        Circle()
            .fill(backgroundColor.gradient)
            .frame(width: size, height: size)
            .overlay {
                Text(initials.isEmpty ? "?" : initials)
                    .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
    }
}

// MARK: - TagChip

/// Reusable capsule chip view for displaying and removing a tag token.
struct TagChip: View {
    /// Tag text to display.
    let tag: String
    /// Callback fired when the remove button is tapped.
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 3) {
            Text(tag)
                .font(.subheadline)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 7)
        .padding(.vertical, 6)
        .background(Color(.tertiarySystemFill), in: Capsule())
        .foregroundStyle(.primary)
    }
}

// MARK: - FlowLayout

/// Custom wrapping layout that flows child views across rows.
struct FlowLayout: Layout {
    /// Horizontal and vertical spacing between items.
    var spacing: CGFloat = 8

    /// Calculates required container size for wrapping children.
    ///
    /// - Parameters:
    ///   - proposal: Proposed container size.
    ///   - subviews: Child subviews to arrange.
    ///   - cache: Layout cache (unused).
    /// - Returns: Computed layout size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let containerWidth = proposal.width ?? .infinity
        var height: CGFloat = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0

        for (i, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            if rowWidth + size.width > containerWidth && i > 0 {
                height += rowHeight + spacing
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: containerWidth, height: height + rowHeight)
    }

    /// Places subviews into wrapped rows within the provided bounds.
    ///
    /// - Parameters:
    ///   - bounds: Available bounds for placement.
    ///   - proposal: Proposed container size.
    ///   - subviews: Child subviews to place.
    ///   - cache: Layout cache (unused).
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        var rowItems: [(Subviews.Element, CGSize, CGFloat)] = []

        func commitRow() {
            for (subview, size, originX) in rowItems {
                subview.place(at: CGPoint(x: originX, y: y), proposal: ProposedViewSize(size))
            }
            y += rowHeight + spacing
            rowHeight = 0
            rowItems.removeAll()
            x = bounds.minX
        }

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, !rowItems.isEmpty {
                commitRow()
            }
            rowItems.append((subview, size, x))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        for (subview, size, originX) in rowItems {
            subview.place(at: CGPoint(x: originX, y: y), proposal: ProposedViewSize(size))
        }
    }
}

// MARK: - String List Editor

/// Inline editor for small string collections with add, edit, and delete actions.
struct StringListEditor: View {
    /// Placeholder shown in the add input field.
    let placeholder: String
    /// Binding to the edited string list.
    @Binding var items: [String]
    @State private var newItem = ""
    @State private var editIndex: Int?
    @State private var editValue = ""
    @FocusState private var focusedEditField: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            existingItemsSection
            addItemRow
        }
        .onChange(of: focusedEditField) { _, newValue in
            if newValue == nil, editIndex != nil {
                commitEdit()
            }
        }
    }

    @ViewBuilder
    private var existingItemsSection: some View {
        if !items.isEmpty {
            VStack(spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    itemRow(index: index, item: item)
                }
            }
        }
    }

    private var addItemRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle.fill")
                .foregroundStyle(.tertiary)
            TextField(placeholder, text: $newItem)
                .font(.subheadline)
                .submitLabel(.done)
                .onSubmit(addItem)
            if !newItem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button(L10n.text("common.add", "Add"), action: addItem)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
    }

    private func itemRow(index: Int, item: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            itemTextView(index: index, item: item)
            itemActionButtons(index: index)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func itemTextView(index: Int, item: String) -> some View {
        if editIndex == index {
            TextField(L10n.text("list.edit_entry", "Edit entry"), text: $editValue, axis: .vertical)
                .font(.subheadline)
                .lineLimit(2...6)
                .focused($focusedEditField, equals: index)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(softWrapped(item))
                .font(.subheadline)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func itemActionButtons(index: Int) -> some View {
        HStack(spacing: 8) {
            if editIndex == index {
                Button(action: commitEdit) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
            } else {
                Button {
                    startEditing(index: index)
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }

            Button {
                withAnimation(.spring(response: 0.3)) {
                    if editIndex == index {
                        cancelEdit()
                    }
                    items.removeSubrange(index...index)
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    /// Appends a unique trimmed item from the add input.
    ///
    /// - Note: Empty values and case-insensitive duplicates are ignored.
    private func addItem() {
        let trimmed = newItem.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !items.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            newItem = ""
            return
        }
        withAnimation(.spring(response: 0.3)) {
            items.append(trimmed)
        }
        newItem = ""
    }

    /// Inserts soft wrap opportunities for long strings to prevent overflow.
    ///
    /// - Parameter value: Source text.
    /// - Returns: Text containing zero-width break opportunities.
    private func softWrapped(_ value: String) -> String {
        guard value.count > 24 else { return value }
        var result = ""
        for (index, char) in value.enumerated() {
            result.append(char)
            if index % 24 == 23 {
                result.append("\u{200B}")
            }
        }
        return result
    }

    /// Enters edit mode for a specific list row.
    ///
    /// - Parameter index: Row index to edit.
    private func startEditing(index: Int) {
        editIndex = index
        editValue = items[index]
        focusedEditField = index
    }

    /// Cancels current edit mode and clears temporary state.
    private func cancelEdit() {
        editIndex = nil
        editValue = ""
        focusedEditField = nil
    }

    /// Commits the active edit operation.
    ///
    /// - Note: Empty edited values remove the row.
    private func commitEdit() {
        guard let index = editIndex else { return }
        let trimmed = editValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            items.removeSubrange(index...index)
        } else {
            items[index] = trimmed
        }
        cancelEdit()
    }
}
