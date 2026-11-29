import SwiftUI

/// Lets `.sheet(item:)` open a logged entry by its id.
private struct LoggedRef: Identifiable {
    let id: LoggedMiles.ID
}

// MARK: - Section on the progress screen

/// "Logged miles": hikes and walks typed in by hand, for when the phone or watch missed them.
struct LoggedMilesSection: View {
    @Environment(HealthStore.self) private var health
    @State private var isAdding = false
    @State private var isShowingAll = false
    @State private var editing: LoggedRef?

    private var log: LoggedMilesStore { health.loggedMiles }

    var body: some View {
        let entries = log.thisYear

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Eyebrow("Logged miles")
                Spacer()
                if !entries.isEmpty {
                    Button {
                        isAdding = true
                    } label: {
                        Label("Log miles", systemImage: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .textCase(.uppercase)
                    }
                    .tint(Theme.trail)
                }
            }

            if entries.isEmpty {
                Button {
                    isAdding = true
                } label: {
                    Label("Log a hike or walk your phone missed", systemImage: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(Theme.inkMuted)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Theme.path, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                        )
                }
                .buttonStyle(.plain)
            } else {
                ForEach(entries.prefix(3)) { entry in
                    Button {
                        editing = LoggedRef(id: entry.id)
                    } label: {
                        LoggedMilesRow(entry: entry)
                    }
                    .buttonStyle(.plain)
                }
                if entries.count > 3 {
                    Button {
                        isShowingAll = true
                    } label: {
                        Text("See all \(entries.count) · \(log.thisYearTotal.milesText) mi this year")
                            .font(.footnote.weight(.semibold))
                    }
                    .tint(Theme.trail)
                }
            }
        }
        .card()
        .sheet(isPresented: $isAdding) {
            LoggedMilesEditor(existing: nil)
                .environment(health)
        }
        .sheet(item: $editing) { ref in
            LoggedMilesEditor(existing: log.entry(id: ref.id))
                .environment(health)
        }
        .sheet(isPresented: $isShowingAll) {
            LoggedMilesScreen()
                .environment(health)
        }
        // Each time Health refreshes, check again how much of a timed outing it already counted.
        .task(id: health.lastUpdated) {
            await log.recheckHealth()
        }
    }
}

/// One logged entry: icon, name, date and the miles it adds.
struct LoggedMilesRow: View {
    let entry: LoggedMiles

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.activity.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.forest)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.inkMuted)
                    .lineLimit(1)
            }
            Spacer()
            Text("+\(entry.countedMiles.milesText)")
                .font(Theme.display(20, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
            Text("MI")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Theme.inkMuted)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the entry to edit or delete it")
    }

    private var detail: String {
        let day = entry.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        guard entry.endTime != nil, entry.alreadyInHealth >= 0.05 else { return day }
        return "\(day) · \(entry.miles.milesText) mi, \(entry.alreadyInHealth.milesText) already in Health"
    }
}

// MARK: - Every logged entry

struct LoggedMilesScreen: View {
    @Environment(HealthStore.self) private var health
    @Environment(\.dismiss) private var dismiss
    @State private var editing: LoggedRef?

    private var log: LoggedMilesStore { health.loggedMiles }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(log.thisYear) { entry in
                        Button {
                            editing = LoggedRef(id: entry.id)
                        } label: {
                            LoggedMilesRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Delete", role: .destructive) {
                                log.delete(id: entry.id)
                                Task { await health.refresh() }
                            }
                        }
                    }
                } footer: {
                    Text("\(log.thisYearTotal.milesText) mi logged by hand this year. Swipe left on an entry to delete it.")
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle("Logged miles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $editing) { ref in
                LoggedMilesEditor(existing: log.entry(id: ref.id))
                    .environment(health)
            }
        }
        .tint(Theme.trail)
    }
}

// MARK: - Add or edit an entry

struct LoggedMilesEditor: View {
    let existing: LoggedMiles?

    enum Unit: String, CaseIterable, Identifiable {
        case miles = "mi", kilometers = "km"
        var id: String { rawValue }
        static let milesPerKilometer = 0.621371
    }

    @Environment(HealthStore.self) private var health
    @Environment(\.dismiss) private var dismiss
    @State private var distance: Double?
    @State private var unit: Unit = .miles
    @State private var date = Date()
    @State private var activity: LoggedMiles.Activity = .hike
    @State private var note = ""
    @State private var trackedPart = false
    @State private var durationMinutes = 120
    @State private var isSaving = false
    @State private var confirmDelete = false
    @FocusState private var distanceFocused: Bool

    private var miles: Double {
        let value = distance ?? 0
        return unit == .miles ? value : value * Unit.milesPerKilometer
    }

    private var isValid: Bool { miles > 0 && miles <= 200 }

    /// From January 1 up to now: only this year's miles count toward the goal.
    private var allowedDates: ClosedRange<Date> {
        let now = Date()
        let start = Calendar.current.dateInterval(of: .year, for: now)?.start ?? now
        return start...now
    }

    /// What Health (and other trackers) already counted on the chosen day, before logged miles.
    private var healthMilesThatDay: Double {
        health.trackedMiles[Calendar.current.startOfDay(for: date)] ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Distance", value: $distance, format: .number.precision(.fractionLength(0...2)))
                            .keyboardType(.decimalPad)
                            .focused($distanceFocused)
                            .font(Theme.display(28, weight: .heavy))
                        Picker("Unit", selection: $unit) {
                            ForEach(Unit.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 110)
                    }
                    DatePicker(trackedPart ? "Started" : "Day",
                               selection: $date,
                               in: allowedDates,
                               displayedComponents: trackedPart ? DatePickerComponents([.date, .hourAndMinute]) : .date)
                } footer: {
                    if unit == .kilometers, isValid {
                        Text("That's \(miles.milesText) miles.")
                    } else if miles > 200 {
                        Text("That's more than 200 miles in one day. Check the distance.")
                    }
                }

                Section("Activity") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LoggedMiles.Activity.allCases) { option in
                                Button {
                                    activity = option
                                } label: {
                                    Label(option.name, systemImage: option.symbol)
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .foregroundStyle(activity == option ? Theme.paper : Theme.ink)
                                        .background(activity == option ? Theme.ink : Color.clear, in: Capsule())
                                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    TextField("Note (optional), like Half Dome", text: $note)
                }

                Section {
                    Toggle("My phone or watch tracked part of it", isOn: $trackedPart.animation())
                    if trackedPart {
                        Stepper(value: $durationMinutes, in: 15...1440, step: 15) {
                            HStack {
                                Text("How long")
                                Spacer()
                                Text(durationText)
                                    .foregroundStyle(Theme.trail)
                                    .monospacedDigit()
                            }
                        }
                    }
                } header: {
                    Text("Avoid counting twice")
                } footer: {
                    Text(overlapFooter)
                }

                if existing != nil {
                    Section {
                        Button("Delete this entry", role: .destructive) {
                            confirmDelete = true
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(existing == nil ? "Log miles" : "Edit logged miles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!isValid || isSaving)
                }
            }
            .confirmationDialog("Delete this entry? Its miles come off your total.",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let existing { health.loggedMiles.delete(id: existing.id) }
                    Task { await health.refresh() }
                    dismiss()
                }
            }
            .onAppear(perform: load)
        }
        .tint(Theme.trail)
    }

    private var durationText: String {
        let hours = durationMinutes / 60
        let minutes = durationMinutes % 60
        switch (hours, minutes) {
        case (0, _): return "\(minutes) min"
        case (_, 0): return "\(hours) h"
        default: return "\(hours) h \(minutes) min"
        }
    }

    private var overlapFooter: String {
        let day = date.formatted(.dateTime.month(.abbreviated).day())
        let already = healthMilesThatDay
        let healthPart = already >= 0.05
            ? "Apple Health already has \(already.milesText) mi on \(day). "
            : ""
        if trackedPart {
            return healthPart + "Set when you started and how long you were out. Whatever Health recorded during that time is taken off, so those miles only count once."
        }
        return healthPart + "Log only the miles your phone or watch missed. If it tracked some of the outing, turn this on and enter the full distance."
    }

    private func load() {
        guard let existing else {
            distanceFocused = true
            return
        }
        distance = existing.miles
        unit = .miles
        date = existing.startTime ?? existing.date
        activity = existing.activity
        note = existing.note
        trackedPart = existing.endTime != nil
        if let duration = existing.duration {
            durationMinutes = max(15, Int(duration / 60))
        }
    }

    private func save() {
        isSaving = true
        var entry = existing ?? LoggedMiles(date: date, miles: miles)
        entry.date = date
        entry.miles = (miles * 100).rounded() / 100
        entry.activity = activity
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.startTime = trackedPart ? date : nil
        entry.duration = trackedPart ? TimeInterval(durationMinutes * 60) : nil
        entry.alreadyInHealth = 0
        let finished = entry
        Task {
            await health.loggedMiles.save(finished)
            dismiss()
            // Refresh so widgets, reminders and groups pick up the new total.
            await health.refresh()
        }
    }
}
