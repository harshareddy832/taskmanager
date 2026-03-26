import SwiftUI

private enum Keys {
    static let active    = "activeTasks"
    static let completed = "completedTasks"
}

class TaskStore: ObservableObject {
    @Published var active: [Task] = []
    @Published var completed: [Task] = []

    private var scheduledItems: [UUID: DispatchWorkItem] = [:]

    var grouped: [(Priority, [Task])] {
        Priority.allCases.compactMap { priority in
            let tasks = active.filter { $0.priority == priority }
            return tasks.isEmpty ? nil : (priority, tasks)
        }
    }

    var completedByDay: [(String, [Task])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: completed.sorted { ($0.completedAt ?? .now) > ($1.completedAt ?? .now) }) { task -> String in
            let date = task.completedAt ?? task.createdAt
            if calendar.isDateInToday(date)     { return "Today" }
            if calendar.isDateInYesterday(date) { return "Yesterday" }
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: date)
        }
        let order = ["Today", "Yesterday"]
        let keys = grouped.keys.sorted { a, b in
            let ai = order.firstIndex(of: a) ?? 999
            let bi = order.firstIndex(of: b) ?? 999
            return ai < bi
        }
        return keys.compactMap { key in
            guard let tasks = grouped[key] else { return nil }
            return (key, tasks)
        }
    }

    init() {
        active    = load(key: Keys.active)
        completed = load(key: Keys.completed)
        // Re-schedule any future reminders after app restart
        for task in active {
            scheduleNotification(for: task)
        }
    }

    // MARK: - Actions

    func add(title: String, priority: Priority, dueDate: Date? = nil) {
        guard !title.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let task = Task(title: title, priority: priority, dueDate: dueDate)
        active.append(task)
        active.sort { $0.priority.sortOrder < $1.priority.sortOrder }
        scheduleNotification(for: task)
        save()
    }

    func complete(_ task: Task) {
        guard let idx = active.firstIndex(where: { $0.id == task.id }) else { return }
        cancelScheduledNotification(for: task)
        var done = active.remove(at: idx)
        done.completedAt = .now
        completed.insert(done, at: 0)
        save()
    }

    func delete(_ task: Task) {
        cancelScheduledNotification(for: task)
        active.removeAll { $0.id == task.id }
        save()
    }

    func update(id: UUID, title: String, priority: Priority, dueDate: Date?, notes: String?) {
        guard let idx = active.firstIndex(where: { $0.id == id }) else { return }
        let oldDueDate = active[idx].dueDate
        active[idx].title    = title
        active[idx].priority = priority
        active[idx].dueDate  = dueDate
        active[idx].notes    = notes
        let updatedTask = active[idx]
        active.sort { $0.priority.sortOrder < $1.priority.sortOrder }
        if oldDueDate != dueDate {
            cancelScheduledNotification(for: updatedTask)
            scheduleNotification(for: updatedTask)
        }
        save()
    }

    func deleteCompleted(_ task: Task) {
        completed.removeAll { $0.id == task.id }
        save()
    }

    func clearCompleted() {
        completed.removeAll()
        save()
    }

    // MARK: - Notifications

    private func scheduleNotification(for task: Task) {
        guard let dueDate = task.dueDate, dueDate > .now else { return }
        let delay = dueDate.timeIntervalSinceNow
        let item = DispatchWorkItem { [weak self] in
            self?.scheduledItems.removeValue(forKey: task.id)
            self?.sendNotification(for: task)
        }
        scheduledItems[task.id] = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func cancelScheduledNotification(for task: Task) {
        scheduledItems[task.id]?.cancel()
        scheduledItems.removeValue(forKey: task.id)
    }

    private func sendNotification(for task: Task) {
        let escapedTitle = task.title
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
            display notification "\(escapedTitle)" with title "Task Reminder" subtitle "\(task.priority.rawValue) priority" sound name "default"
            """
        DispatchQueue.global(qos: .utility).async {
            var error: NSDictionary?
            NSAppleScript(source: script)?.executeAndReturnError(&error)
        }
    }

    // MARK: - Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(active)    { UserDefaults.standard.set(data, forKey: Keys.active) }
        if let data = try? JSONEncoder().encode(completed) { UserDefaults.standard.set(data, forKey: Keys.completed) }
    }

    private func load(key: String) -> [Task] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([Task].self, from: data)
        else { return [] }
        return decoded
    }
}
