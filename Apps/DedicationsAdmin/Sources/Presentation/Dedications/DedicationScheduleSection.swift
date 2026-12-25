import DedicationsAdminPresentation
import Foundation
import SwiftUI

/// The optional period in which the dedication is shown. Dates are stored as instants, and
/// picked in the time zone shown here.
struct DedicationScheduleSection: View {
    let viewModel: DedicationEditorViewModel

    @State private var timeZoneID = TimeZone.current.identifier
    @Environment(\.locale) private var locale

    private typealias DatePath = WritableKeyPath<DedicationForm, Date?> & Sendable

    var body: some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("dedication.schedule.hasStart", isOn: hasDate(\.startDate))
            if viewModel.form.startDate != nil {
                DatePicker("dedication.schedule.start", selection: date(\.startDate))
            }
            Toggle("dedication.schedule.hasEnd", isOn: hasDate(\.endDate))
            if viewModel.form.endDate != nil {
                DatePicker("dedication.schedule.end", selection: date(\.endDate))
            }
            if viewModel.form.startDate != nil || viewModel.form.endDate != nil {
                Picker("dedication.schedule.timeZone", selection: $timeZoneID) {
                    ForEach(timeZoneIDs, id: \.self) { identifier in
                        Text(identifier.replacing("_", with: " ")).tag(identifier)
                    }
                }
                .pickerStyle(.navigationLink)
            }
        } header: {
            Text("dedication.schedule")
        } footer: {
            if viewModel.form.startDate != nil || viewModel.form.endDate != nil {
                Text("dedication.schedule.timeZoneNote \(zoneName)")
            }
        }
        .environment(\.timeZone, timeZone)
    }

    private var timeZone: TimeZone {
        TimeZone(identifier: timeZoneID) ?? .current
    }

    private var zoneName: String {
        timeZone.localizedName(for: .generic, locale: locale) ?? timeZoneID
    }

    /// The known time zones, and the device's own if it is not among them.
    private var timeZoneIDs: [String] {
        let known = TimeZone.knownTimeZoneIdentifiers
        let own = TimeZone.current.identifier
        return known.contains(own) ? known : [own] + known
    }

    private func hasDate(_ path: DatePath) -> Binding<Bool> {
        Binding {
            viewModel.form[keyPath: path] != nil
        } set: { isOn in
            viewModel.form[keyPath: path] = isOn ? suggestedDate(path) : nil
        }
    }

    private func date(_ path: DatePath) -> Binding<Date> {
        Binding {
            viewModel.form[keyPath: path] ?? .now
        } set: {
            viewModel.form[keyPath: path] = $0
        }
    }

    /// The current minute for a start, and a month after the start for an end. The pickers do
    /// not show seconds, so there are none.
    private func suggestedDate(_ path: DatePath) -> Date {
        let minute = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now
        guard path == \.endDate else {
            return minute
        }
        let start = viewModel.form.startDate ?? minute
        return Calendar.current.date(byAdding: .month, value: 1, to: start) ?? start
    }
}
