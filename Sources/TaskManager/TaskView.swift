import SwiftUI
import AppKit

enum TaskTab { case active, completed }

struct TaskView: View {
    @EnvironmentObject var store: TaskStore
    @State private var tab: TaskTab = .active
    @State private var newTitle = ""
    @State private var newPriority: Priority = .medium
    @State private var showDueDatePicker = false
    @State private var newDueDate = Date().addingTimeInterval(3600)
    @State private var searchText = ""
    @State private var showSearch = false

    var body: some View {
        VStack(spacing: 0) {
            header
            addBar
            Divider()
            content
            Divider()
            footer
        }
        .frame(width: 320, height: 480)
    }

    // MARK: - Header

    var header: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    tabButton("Tasks", tab: .active)
                    tabButton("Done", tab: .completed)
                }
                .padding(3)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)

                Spacer()

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSearch.toggle()
                        if !showSearch { searchText = "" }
                    }
                }) {
                    Image(systemName: showSearch ? "magnifyingglass.circle.fill" : "magnifyingglass")
                        .font(.system(size: 13))
                        .foregroundColor(showSearch ? .accentColor : .secondary.opacity(0.7))
                }
                .buttonStyle(.plain)

                if tab == .completed && !store.completed.isEmpty {
                    Button("Clear") { store.clearCompleted() }
                        .buttonStyle(.plain)
                        .foregroundColor(.red)
                        .font(.caption)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if showSearch {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    TextField("Search tasks...", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !searchText.isEmpty {
                        Button(action: { searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .clipped()
    }

    func tabButton(_ title: String, tab: TaskTab) -> some View {
        let active = self.tab == tab
        return Button(action: { self.tab = tab }) {
            Text(title)
                .font(.system(size: 12, weight: active ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(active ? Color.accentColor.opacity(0.12) : Color.clear)
                .cornerRadius(6)
                .foregroundColor(active ? .accentColor : .secondary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Add Bar

    var addBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("Add a task...", text: $newTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .onSubmit { submitTask() }

                Button(action: {
                    showDueDatePicker.toggle()
                    if showDueDatePicker {
                        newDueDate = Date().addingTimeInterval(3600)
                    }
                }) {
                    Image(systemName: showDueDatePicker ? "bell.fill" : "bell")
                        .font(.system(size: 13))
                        .foregroundColor(showDueDatePicker ? .accentColor : .secondary.opacity(0.6))
                }
                .buttonStyle(.plain)

                Menu {
                    ForEach(Priority.allCases) { p in
                        Button(action: { newPriority = p }) {
                            Label(p.rawValue, systemImage: p.icon)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: newPriority.icon)
                            .font(.system(size: 11))
                        Text(newPriority.rawValue)
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(newPriority.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(newPriority.color.opacity(0.1))
                    .cornerRadius(6)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button(action: submitTask) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(newTitle.isEmpty ? .secondary.opacity(0.4) : .accentColor)
                }
                .buttonStyle(.plain)
                .disabled(newTitle.isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, showDueDatePicker ? 4 : 8)

            if showDueDatePicker {
                DatePicker(
                    "",
                    selection: $newDueDate,
                    in: Date()...,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .labelsHidden()
                .datePickerStyle(.stepperField)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
        .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
    }

    private func submitTask() {
        store.add(
            title: newTitle,
            priority: newPriority,
            dueDate: showDueDatePicker ? newDueDate : nil
        )
        newTitle = ""
        showDueDatePicker = false
    }

    // MARK: - Filtered Data

    private var filteredGrouped: [(Priority, [Task])] {
        guard showSearch && !searchText.isEmpty else { return store.grouped }
        let q = searchText.lowercased()
        return store.grouped.compactMap { (priority, tasks) in
            let matching = tasks.filter {
                $0.title.lowercased().contains(q) ||
                ($0.notes?.lowercased().contains(q) ?? false)
            }
            return matching.isEmpty ? nil : (priority, matching)
        }
    }

    private var filteredCompletedByDay: [(String, [Task])] {
        guard showSearch && !searchText.isEmpty else { return store.completedByDay }
        let q = searchText.lowercased()
        return store.completedByDay.compactMap { (day, tasks) in
            let matching = tasks.filter {
                $0.title.lowercased().contains(q) ||
                ($0.notes?.lowercased().contains(q) ?? false)
            }
            return matching.isEmpty ? nil : (day, matching)
        }
    }

    // MARK: - Content

    @ViewBuilder
    var content: some View {
        if tab == .active {
            activeList
        } else {
            completedList
        }
    }

    var activeList: some View {
        Group {
            if store.active.isEmpty {
                emptyState(icon: "checklist", message: "No tasks yet\nAdd one above")
            } else if filteredGrouped.isEmpty {
                emptyState(icon: "magnifyingglass", message: "No results for\n\"\(searchText)\"")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(filteredGrouped, id: \.0) { priority, tasks in
                            HStack(spacing: 5) {
                                Image(systemName: priority.icon)
                                    .font(.system(size: 10, weight: .semibold))
                                Text(priority.rawValue.uppercased())
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .foregroundColor(priority.color)
                            .padding(.horizontal, 14)
                            .padding(.top, 10)
                            .padding(.bottom, 4)

                            ForEach(tasks) { task in
                                ActiveTaskRow(task: task)
                                    .environmentObject(store)
                            }
                        }
                    }
                    .padding(.bottom, 8)
                }
            }
        }
    }

    var completedList: some View {
        Group {
            if store.completed.isEmpty {
                emptyState(icon: "checkmark.seal", message: "No completed tasks yet")
            } else if filteredCompletedByDay.isEmpty {
                emptyState(icon: "magnifyingglass", message: "No results for\n\"\(searchText)\"")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(filteredCompletedByDay, id: \.0) { day, tasks in
                            Text(day.uppercased())
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 14)
                                .padding(.top, 10)
                                .padding(.bottom, 4)

                            ForEach(tasks) { task in
                                CompletedTaskRow(task: task)
                                    .environmentObject(store)
                            }
                        }
                    }
                    .padding(.bottom, 8)
                }
            }
        }
    }

    func emptyState(icon: String, message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundColor(.secondary.opacity(0.35))
            Text(message)
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    // MARK: - Footer

    var footer: some View {
        HStack {
            if tab == .active {
                Text("\(store.active.count) task\(store.active.count == 1 ? "" : "s")")
            } else {
                Text("\(store.completed.count) completed")
            }
            Spacer()
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }
}

// MARK: - Due Date Label

private func dueDateLabel(_ dueDate: Date) -> String {
    let now = Date.now
    let calendar = Calendar.current
    if dueDate < now {
        return "Overdue"
    }
    let formatter = DateFormatter()
    formatter.amSymbol = "AM"
    formatter.pmSymbol = "PM"
    if calendar.isDateInToday(dueDate) {
        formatter.dateFormat = "'Today at' h:mm a"
    } else if calendar.isDateInTomorrow(dueDate) {
        formatter.dateFormat = "'Tomorrow at' h:mm a"
    } else {
        formatter.dateFormat = "MMM d 'at' h:mm a"
    }
    return formatter.string(from: dueDate)
}

// MARK: - Active Row

struct ActiveTaskRow: View {
    let task: Task
    @EnvironmentObject var store: TaskStore
    @State private var isHovered = false
    @State private var isEditing = false
    @State private var editTitle = ""
    @State private var editPriority: Priority = .medium
    @State private var editShowDueDate = false
    @State private var editDueDate = Date().addingTimeInterval(3600)
    @State private var editNotes = ""

    private var isOverdue: Bool {
        guard let due = task.dueDate else { return false }
        return due < .now
    }

    var body: some View {
        Group {
            if isEditing {
                editRow
            } else {
                displayRow
            }
        }
        .animation(.easeInOut(duration: 0.18), value: isEditing)
        .padding(.horizontal, 6)
    }

    // MARK: Display Row

    private var displayRow: some View {
        HStack(spacing: 10) {
            Button(action: { store.complete(task) }) {
                Image(systemName: isHovered ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundColor(isHovered ? .green : .secondary.opacity(0.5))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 13))
                    .lineLimit(2)

                if let dueDate = task.dueDate {
                    HStack(spacing: 3) {
                        Image(systemName: isOverdue ? "clock.badge.exclamationmark" : "clock")
                            .font(.system(size: 9))
                        Text(dueDateLabel(dueDate))
                            .font(.caption2)
                    }
                    .foregroundColor(isOverdue ? .red : .secondary.opacity(0.7))
                }

                if let notes = task.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.6))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(task.priority.rawValue)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(task.priority.color)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(task.priority.color.opacity(0.1))
                .cornerRadius(4)

            if isHovered {
                Button(action: { enterEditMode() }) {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.7))
                }
                .buttonStyle(.plain)

                Button(action: { store.delete(task) }) {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundColor(.red.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovered ? Color(NSColor.selectedContentBackgroundColor).opacity(0.2) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    // MARK: Edit Row

    private var editRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Hidden cancel button for Escape key
            Button("", action: cancelEdit)
                .keyboardShortcut(.escape, modifiers: [])
                .frame(width: 0, height: 0)
                .hidden()

            TextField("Title", text: $editTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(6)
                .background(Color(NSColor.textBackgroundColor))
                .cornerRadius(6)

            HStack(spacing: 8) {
                Menu {
                    ForEach(Priority.allCases) { p in
                        Button(action: { editPriority = p }) {
                            Label(p.rawValue, systemImage: p.icon)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: editPriority.icon).font(.system(size: 11))
                        Text(editPriority.rawValue).font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(editPriority.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(editPriority.color.opacity(0.1))
                    .cornerRadius(6)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Spacer()

                Button(action: {
                    editShowDueDate.toggle()
                    if editShowDueDate && task.dueDate == nil {
                        editDueDate = Date().addingTimeInterval(3600)
                    }
                }) {
                    Image(systemName: editShowDueDate ? "bell.fill" : "bell")
                        .font(.system(size: 13))
                        .foregroundColor(editShowDueDate ? .accentColor : .secondary.opacity(0.6))
                }
                .buttonStyle(.plain)
            }

            if editShowDueDate {
                DatePicker(
                    "",
                    selection: $editDueDate,
                    in: Date()...,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .labelsHidden()
                .datePickerStyle(.stepperField)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Notes")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                TextEditor(text: $editNotes)
                    .font(.system(size: 12))
                    .frame(height: 60)
                    .scrollContentBackground(.hidden)
                    .background(Color(NSColor.textBackgroundColor))
                    .cornerRadius(6)
            }

            HStack {
                Spacer()
                Button("Cancel", action: cancelEdit)
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
                    .font(.system(size: 12))

                Button("Save", action: saveEdit)
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.plain)
                    .foregroundColor(.accentColor)
                    .font(.system(size: 12, weight: .semibold))
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(NSColor.controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.accentColor.opacity(0.25), lineWidth: 1)
                )
        )
    }

    // MARK: Edit Helpers

    private func enterEditMode() {
        editTitle        = task.title
        editPriority     = task.priority
        editNotes        = task.notes ?? ""
        if let due = task.dueDate {
            editShowDueDate = true
            editDueDate     = due
        } else {
            editShowDueDate = false
            editDueDate     = Date().addingTimeInterval(3600)
        }
        isHovered = false
        isEditing = true
    }

    private func saveEdit() {
        let trimmed = editTitle.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let notes = editNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        store.update(
            id:       task.id,
            title:    trimmed,
            priority: editPriority,
            dueDate:  editShowDueDate ? editDueDate : nil,
            notes:    notes.isEmpty ? nil : notes
        )
        isEditing = false
    }

    private func cancelEdit() {
        isEditing = false
    }
}

// MARK: - Completed Row

struct CompletedTaskRow: View {
    let task: Task
    @EnvironmentObject var store: TaskStore
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16))
                .foregroundColor(.green.opacity(0.7))

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 13))
                    .strikethrough(true, color: .secondary)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                if let completedAt = task.completedAt {
                    Text(completedAt, style: .relative)
                        .font(.caption2)
                        .foregroundColor(.secondary.opacity(0.7))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(task.priority.rawValue)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(task.priority.color.opacity(0.7))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(task.priority.color.opacity(0.07))
                .cornerRadius(4)

            if isHovered {
                Button(action: { store.deleteCompleted(task) }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovered ? Color(NSColor.selectedContentBackgroundColor).opacity(0.15) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .padding(.horizontal, 6)
    }
}
