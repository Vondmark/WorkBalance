import SwiftData
import SwiftUI

struct BulkMissingWorkDaysView: View {
    let modelContext: ModelContext
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
#if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
#endif
    @State private var viewModel = BulkMissingWorkDaysViewModel()

    var body: some View {
        List {
            Section {
                DatePicker(
                    selection: startDateBinding,
                    displayedComponents: [.date]
                ) {
                    Text(TodayLocalization.BulkMissing.startDate)
                }
            } footer: {
                Text(TodayLocalization.BulkMissing.startDateFooter)
            }

            if !viewModel.rows.isEmpty {
                Section {
                    Toggle(isOn: allRowsSelectedBinding) {
                        Label {
                            Text(TodayLocalization.BulkMissing.selectAll)
                        } icon: {
                            Image(systemName: "checkmark.circle")
                        }
                    }
                }
            }

            Section {
                if viewModel.rows.isEmpty {
                    ContentUnavailableView {
                        Label {
                            Text(TodayLocalization.BulkMissing.emptyTitle)
                        } icon: {
                            Image(systemName: "checkmark.circle")
                        }
                    } description: {
                        Text(TodayLocalization.BulkMissing.emptyMessage)
                    }
                } else {
                    ForEach($viewModel.rows) { $row in
                        BulkMissingWorkDayRowView(
                            row: $row,
                            workedTimeText: viewModel.workedTimeText(for: row)
                        )
                    }
                }
            } header: {
                Text(TodayLocalization.BulkMissing.missingDaysSection)
            }
        }
        .workBalanceBulkMissingListStyle()
        .navigationTitle(TodayLocalization.BulkMissing.title)
        .navigationBarBackButtonHidden(usesDuoNavigationBackButton)
        .toolbar {
            if usesDuoNavigationBackButton {
                ToolbarItem(placement: .navigation) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .accessibilityLabel(TodayLocalization.Common.back)
                }
            }

            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        viewModel.applyFirstSelectedTimesToAll()
                    } label: {
                        Label {
                            Text(TodayLocalization.BulkMissing.applyTimeToAll)
                        } icon: {
                            Image(systemName: "clock.arrow.circlepath")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(TodayLocalization.BulkMissing.moreActions)
                .disabled(viewModel.rows.isEmpty)
            }
        }
        .safeAreaInset(edge: .bottom) {
            saveButtonBar
        }
        .onAppear {
            viewModel.loadMissingWorkDays(modelContext: modelContext)
        }
    }

    private var usesDuoNavigationBackButton: Bool {
#if os(iOS)
        horizontalSizeClass == .regular && verticalSizeClass == .regular
#else
        false
#endif
    }

    private var saveButtonBar: some View {
        WorkBalanceBottomActionBar(
            title: viewModel.saveButtonTitle,
            systemImage: "checkmark.circle.fill",
            isDisabled: !viewModel.hasSelectedRows
        ) {
            saveSelectedRows()
        }
    }

    private var startDateBinding: Binding<Date> {
        Binding(
            get: { viewModel.startDate },
            set: { newValue in
                viewModel.startDate = newValue
                viewModel.loadMissingWorkDays(modelContext: modelContext)
            }
        )
    }

    private var allRowsSelectedBinding: Binding<Bool> {
        Binding(
            get: { viewModel.areAllRowsSelected },
            set: { viewModel.setAllRowsSelected($0) }
        )
    }

    private func saveSelectedRows() {
        if viewModel.saveSelectedRows(modelContext: modelContext) {
            onSaved()
            dismiss()
        }
    }
}

private struct BulkMissingWorkDayRowView: View {
    @Binding var row: BulkMissingWorkDayRow
    let workedTimeText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $row.isSelected) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(row.dateText)
                        .font(.headline)
                    Text(row.weekdayText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            DatePicker(
                selection: $row.checkIn,
                displayedComponents: [.hourAndMinute]
            ) {
                Text(TodayLocalization.Today.checkInTime)
            }
            .disabled(!row.isSelected)

            DatePicker(
                selection: $row.checkOut,
                displayedComponents: [.hourAndMinute]
            ) {
                Text(TodayLocalization.Today.checkOutTime)
            }
            .disabled(!row.isSelected)

            LabeledContent {
                Text(workedTimeText)
                    .fontWeight(.semibold)
            } label: {
                Text(TodayLocalization.History.workedTime)
            }
            .foregroundStyle(row.isSelected ? Color.primary : Color.secondary)
        }
        .padding(.vertical, 6)
    }
}

private extension View {
    @ViewBuilder
    func workBalanceBulkMissingListStyle() -> some View {
#if os(iOS)
        self.listStyle(.insetGrouped)
#else
        self.listStyle(.automatic)
#endif
    }
}

#Preview {
    NavigationStack {
        BulkMissingWorkDaysView(
            modelContext: bulkMissingPreviewContainer.mainContext,
            onSaved: {}
        )
    }
    .modelContainer(bulkMissingPreviewContainer)
}

@MainActor
private let bulkMissingPreviewContainer: ModelContainer = {
    let schema = Schema([WorkDay.self])
    let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: schema, configurations: [configuration])
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date())

    if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
       let checkIn = calendar.date(bySettingHour: 8, minute: 30, second: 0, of: yesterday),
       let checkOut = calendar.date(bySettingHour: 17, minute: 15, second: 0, of: yesterday) {
        container.mainContext.insert(
            WorkDay(
                day: yesterday,
                checkIn: checkIn,
                checkOut: checkOut
            )
        )
    }

    return container
}()
