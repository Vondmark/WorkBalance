import SwiftUI

struct SettingsView: View {
    let onAppLanguageChanged: (AppLanguage) -> Void
    let onTimeFormatChanged: (TimeFormat) -> Void

    @State private var viewModel = SettingsViewModel()

    init(
        onAppLanguageChanged: @escaping (AppLanguage) -> Void = { _ in },
        onTimeFormatChanged: @escaping (TimeFormat) -> Void = { _ in }
    ) {
        self.onAppLanguageChanged = onAppLanguageChanged
        self.onTimeFormatChanged = onTimeFormatChanged
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(
                        selection: Binding(
                            get: { viewModel.appLanguage },
                            set: { language in
                                viewModel.updateAppLanguage(language)
                                onAppLanguageChanged(language)
                            }
                        )
                    ) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(TodayLocalization.Settings.title(for: language))
                                .tag(language)
                        }
                    } label: {
                        Text(TodayLocalization.Settings.appLanguage)
                    }
                } footer: {
                    Text(TodayLocalization.Settings.appLanguageFooter)
                }

                Section {
                    Picker(
                        selection: Binding(
                            get: { viewModel.timeFormat },
                            set: { timeFormat in
                                viewModel.updateTimeFormat(timeFormat)
                                onTimeFormatChanged(timeFormat)
                            }
                        )
                    ) {
                        ForEach(TimeFormat.allCases) { timeFormat in
                            Text(timeFormat.title)
                                .tag(timeFormat)
                        }
                    } label: {
                        Text(TodayLocalization.Settings.timeFormat)
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text(TodayLocalization.Settings.timeFormatFooter)
                }

                Section {
                    Stepper(
                        value: Binding(
                            get: { viewModel.standardWorkdayMinutes },
                            set: { viewModel.updateStandardWorkdayMinutes($0) }
                        ),
                        in: 60...(16 * 60),
                        step: 15
                    ) {
                        LabeledContent {
                            Text(viewModel.standardWorkdayText)
                                .foregroundStyle(.secondary)
                        } label: {
                            Text(TodayLocalization.Settings.standardWorkdayDuration)
                        }
                    }
                } footer: {
                    Text(TodayLocalization.Settings.standardWorkdayFooter)
                }

                Section {
                    Stepper(
                        value: Binding(
                            get: { viewModel.defaultLunchBreakMinutes },
                            set: { viewModel.updateDefaultLunchBreakMinutes($0) }
                        ),
                        in: 0...(3 * 60),
                        step: 5
                    ) {
                        LabeledContent {
                            Text(viewModel.defaultLunchBreakText)
                                .foregroundStyle(.secondary)
                        } label: {
                            Text(TodayLocalization.Settings.defaultLunchBreakDuration)
                        }
                    }
                } footer: {
                    Text(TodayLocalization.Settings.defaultLunchBreakFooter)
                }

                Section {
                    Toggle(
                        isOn: Binding(
                            get: { viewModel.flexibleStartEnabled },
                            set: { viewModel.updateFlexibleStartEnabled($0) }
                        )
                    ) {
                        Text(TodayLocalization.Settings.flexibleStart)
                    }

                    if viewModel.flexibleStartEnabled {
                        DatePicker(
                            selection: Binding(
                                get: { viewModel.flexibleDayEndTime },
                                set: { viewModel.updateFlexibleDayEndTime($0) }
                            ),
                            displayedComponents: [.hourAndMinute]
                        ) {
                            Text(TodayLocalization.Settings.flexibleDayEndTime)
                        }
                    }
                } footer: {
                    Text(TodayLocalization.Settings.flexibleStartFooter)
                }

                Section {
                    Toggle(
                        isOn: Binding(
                            get: { viewModel.confirmsWorkDayDeletion },
                            set: { viewModel.updateConfirmsWorkDayDeletion($0) }
                        )
                    ) {
                        Text(TodayLocalization.Settings.confirmWorkDayDeletion)
                    }
                } footer: {
                    Text(TodayLocalization.Settings.confirmWorkDayDeletionFooter)
                }
            }
            .navigationTitle(TodayLocalization.Settings.title)
        }
    }
}

#Preview {
    SettingsView()
}
