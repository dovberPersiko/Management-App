import DedicationsAdminPresentation
import SwiftUI

/// The optional period in which the dedication is shown.
struct DedicationScheduleSection: View {
    let viewModel: DedicationEditorViewModel

    private typealias DatePath = WritableKeyPath<DedicationForm, Date?> & Sendable

    var body: some View {
        @Bindable var viewModel = viewModel

        Section("dedication.schedule") {
            Toggle("dedication.schedule.hasStart", isOn: hasDate(\.startDate))
            if viewModel.form.startDate != nil {
                DatePicker("dedication.schedule.start", selection: date(\.startDate))
            }
            Toggle("dedication.schedule.hasEnd", isOn: hasDate(\.endDate))
            if viewModel.form.endDate != nil {
                DatePicker("dedication.schedule.end", selection: date(\.endDate))
            }
        }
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

    /// Now for a start, and a month after the start for an end.
    private func suggestedDate(_ path: DatePath) -> Date {
        guard path == \.endDate else {
            return .now
        }
        let start = viewModel.form.startDate ?? .now
        return Calendar.current.date(byAdding: .month, value: 1, to: start) ?? start
    }
}
