import AadatCore
import SwiftUI

/// The window shown when the menu bar item is clicked.
struct MenuContentView: View {
    @ObservedObject var controller: BoardController
    @State private var newTitle = ""
    @State private var addToTomorrow = false
    @State private var showingTomorrow = true
    @State private var showingDeleted = false
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            addField
            todaySection
            tomorrowSection
            deletedSection
            if let error = controller.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            footer
        }
        .padding(12)
        .frame(width: 360)
        .animation(.easeInOut(duration: 0.2), value: controller.board)
        .onAppear {
            controller.checkDay()
            controller.refreshLoginItemState()
            fieldFocused = true
        }
    }

    // MARK: Header

    private var header: some View {
        let board = controller.board
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Today").font(.headline)
            Text(board.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .foregroundStyle(.secondary)
            Spacer()
            if board.totalCount > 0 {
                Text("\(board.doneCount) of \(board.totalCount) done")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Adding

    private var addField: some View {
        HStack(spacing: 8) {
            TextField("New task", text: $newTitle)
                .textFieldStyle(.roundedBorder)
                .focused($fieldFocused)
                .onSubmit(add)
            Picker("Add to", selection: $addToTomorrow) {
                Text("Today").tag(false)
                Text("Tomorrow").tag(true)
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .help("Choose the list new tasks go to")
        }
    }

    private func add() {
        controller.add(newTitle, to: addToTomorrow ? .tomorrow : .today)
        newTitle = ""
        fieldFocused = true
    }

    // MARK: Today

    @ViewBuilder
    private var todaySection: some View {
        let today = controller.board.today
        if today.isEmpty {
            Text("No tasks for today")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: "Tasks", count: today.count) {
                    if controller.board.doneCount > 0 {
                        Button("Clear Done", action: controller.clearDone)
                            .buttonStyle(.link)
                            .font(.subheadline)
                            .help("Move finished tasks to Recently Deleted")
                    }
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(today) { item in
                            TaskRow(item: item, list: .today, controller: controller)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }
                .frame(maxHeight: 320)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Tomorrow

    @ViewBuilder
    private var tomorrowSection: some View {
        let tomorrow = controller.board.tomorrow
        if !tomorrow.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: "Tomorrow", count: tomorrow.count, expanded: $showingTomorrow)
                if showingTomorrow {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(tomorrow) { item in
                                TaskRow(item: item, list: .tomorrow, controller: controller)
                                    .transition(.opacity)
                            }
                        }
                    }
                    .frame(maxHeight: 160)
                    .fixedSize(horizontal: false, vertical: true)
                    Text("These move to Today at midnight.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 6)
                }
            }
        }
    }

    // MARK: Recently deleted

    @ViewBuilder
    private var deletedSection: some View {
        let deleted = controller.board.deleted
        if !deleted.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: "Recently Deleted", count: deleted.count, expanded: $showingDeleted) {
                    if showingDeleted {
                        Button("Empty", action: controller.emptyDeleted)
                            .buttonStyle(.link)
                            .font(.subheadline)
                            .help("Delete all of these now")
                    }
                }
                if showingDeleted {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(deleted) { entry in
                                DeletedRow(entry: entry, controller: controller)
                                    .transition(.opacity)
                            }
                        }
                    }
                    .frame(maxHeight: 160)
                    .fixedSize(horizontal: false, vertical: true)
                    Text("Deleted tasks are kept for 24 hours.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 6)
                }
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle(isOn: Binding(
                    get: { controller.loginItemState == .enabled },
                    set: { controller.setLaunchAtLogin($0) }
                )) {
                    Text("Open at login")
                }
                .toggleStyle(.checkbox)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
                .help("Quit Aadat (⌘Q)")
            }
            .controlSize(.small)
            if controller.loginItemState == .requiresApproval {
                Button("Allow Aadat in Login Items settings", action: controller.openLoginItemSettings)
                    .buttonStyle(.link)
                    .font(.caption)
            }
        }
    }
}

// MARK: - Section header

/// A section title with a count, optionally collapsible, with an optional trailing control.
private struct SectionHeader<Trailing: View>: View {
    let title: String
    let count: Int
    var expanded: Binding<Bool>?
    @ViewBuilder var trailing: Trailing

    init(title: String, count: Int, expanded: Binding<Bool>? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.count = count
        self.expanded = expanded
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 6) {
            Button {
                if let expanded { withAnimation(.easeInOut(duration: 0.2)) { expanded.wrappedValue.toggle() } }
            } label: {
                HStack(spacing: 6) {
                    if let expanded {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .rotationEffect(.degrees(expanded.wrappedValue ? 90 : 0))
                            .frame(width: 10)
                            .foregroundStyle(.secondary)
                    }
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("\(count)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(expanded != nil)
            trailing
        }
        .padding(.horizontal, 6)
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(title: String, count: Int, expanded: Binding<Bool>? = nil) {
        self.init(title: title, count: count, expanded: expanded) { EmptyView() }
    }
}

// MARK: - Task row

private struct TaskRow: View {
    let item: TodoItem
    let list: DayBoard.List
    @ObservedObject var controller: BoardController
    @State private var hovering = false
    @State private var editing = false
    @State private var draft = ""
    @State private var noteDraft = ""
    @FocusState private var focus: EditField?

    private enum EditField { case title, note }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if list == .today {
                Toggle(isOn: Binding(
                    get: { item.isDone },
                    set: { _ in controller.toggleDone(item) }
                )) {
                    Text(item.title)
                }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .help(item.isDone ? "Mark not done" : "Mark done")
            }

            if editing {
                editor
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .strikethrough(item.isDone, color: .secondary)
                        .foregroundStyle(item.isDone ? .secondary : .primary)
                        .lineLimit(3)
                    if let note = item.note {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .help(note)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { startEdit(.title) }
            }

            if hovering && !editing {
                actions.transition(.opacity)
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(RowBackground(hovering: hovering))
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { self.hovering = hovering } }
        .contextMenu {
            if list == .today && !item.isDone {
                Button("Push to Tomorrow") { controller.pushToTomorrow(item) }
            }
            if list == .tomorrow {
                Button("Move to Today") { controller.moveToToday(item) }
            }
            Button("Edit") { startEdit(.title) }
            Button(item.note == nil ? "Add Note" : "Edit Note") { startEdit(.note) }
            if item.note != nil {
                Button("Remove Note") { controller.setNote(item, to: "") }
            }
            Divider()
            Button("Delete") { controller.remove(item) }
        }
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 8) {
            if list == .today && !item.isDone {
                RowIcon("arrow.right", help: "Push to tomorrow") { controller.pushToTomorrow(item) }
            }
            if list == .tomorrow {
                RowIcon("arrow.uturn.backward", help: "Move back to today") { controller.moveToToday(item) }
            }
            RowIcon("pencil", help: item.note == nil ? "Add a note" : "Edit task and note") {
                startEdit(item.note == nil ? .note : .title)
            }
            RowIcon("trash", help: "Delete (kept in Recently Deleted for 24 hours)") { controller.remove(item) }
        }
    }

    /// Title and note fields, each labelled so it is clear which one is being edited.
    /// Return saves, Escape cancels, Tab moves between the fields.
    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            EditorField(label: "Title") {
                TextField("Task name", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .focused($focus, equals: .title)
                    .onSubmit(commitEdit)
            }
            EditorField(label: "Note") {
                TextField("Optional details", text: $noteDraft, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2...5)
                    .focused($focus, equals: .note)
                    .onSubmit(commitEdit)
            }
            HStack {
                Text("Return to save · Esc to cancel")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
                Text("\(noteDraft.count)/\(DayBoard.maximumNoteLength)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(noteDraft.count > DayBoard.maximumNoteLength ? Color.red : Color.secondary.opacity(0.6))
                    .opacity(focus == .note ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onExitCommand(perform: cancelEdit)
        .onChange(of: focus) { field in
            // Clicking outside the row saves, like other macOS lists.
            if field == nil { commitEdit() }
        }
    }

    private func startEdit(_ field: EditField) {
        draft = item.title
        noteDraft = item.note ?? ""
        editing = true
        // Focus once the fields exist.
        DispatchQueue.main.async { focus = field }
    }

    private func commitEdit() {
        guard editing else { return }
        editing = false
        focus = nil
        controller.rename(item, to: draft)
        controller.setNote(item, to: noteDraft)
    }

    private func cancelEdit() {
        editing = false
        focus = nil
    }
}

/// A labelled input used in the task editor.
private struct EditorField<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            content
        }
    }
}

// MARK: - Deleted row

private struct DeletedRow: View {
    let entry: DeletedItem
    @ObservedObject var controller: BoardController
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            Text(entry.item.title)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if hovering {
                HStack(spacing: 8) {
                    RowIcon("arrow.uturn.backward", help: "Restore") { controller.restore(entry) }
                    RowIcon("xmark", help: "Delete now") { controller.deleteForever(entry) }
                }
                .transition(.opacity)
            } else {
                Text("\(entry.list == .today ? "Today" : "Tomorrow") · \(timeLeft)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.tertiary)
                    .fixedSize()
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(RowBackground(hovering: hovering))
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { self.hovering = hovering } }
        .contextMenu {
            Button("Restore") { controller.restore(entry) }
            Divider()
            Button("Delete Now") { controller.deleteForever(entry) }
        }
    }

    private var timeLeft: String {
        let seconds = max(0, entry.expiresAt.timeIntervalSinceNow)
        let hours = Int(seconds / 3600)
        return hours >= 1 ? "\(hours)h left" : "\(max(1, Int(seconds / 60)))m left"
    }
}

// MARK: - Shared pieces

private struct RowBackground: View {
    let hovering: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(hovering ? Color.primary.opacity(0.06) : .clear)
    }
}

private struct RowIcon: View {
    let systemImage: String
    let help: String
    let action: () -> Void

    init(_ systemImage: String, help: String, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.help = help
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}
