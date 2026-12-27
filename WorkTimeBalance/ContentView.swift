import SwiftData
import SwiftUI

private struct WorkBalanceTabNavigation: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        let tabs = content.tabViewStyle(.sidebarAdaptable)
        if #available(iOS 27.0, *) {
            tabs.defaultTabBarPlacement(.sidebar)
        } else {
            tabs
        }
        #elseif os(macOS)
        content.tabViewStyle(.sidebarAdaptable)
        #else
        content
        #endif
    }
}

private enum WorkBalanceTab: Hashable {
    case today
    case history
    case settings
}

struct ContentView: View {
    @AppStorage(
        AppSettingsStore.appLanguageKey,
        store: AppSettingsStore.sharedUserDefaults
    ) private var appLanguageRawValue = AppLanguage.system.rawValue
    @AppStorage(
        AppSettingsStore.timeFormatKey,
        store: AppSettingsStore.sharedUserDefaults
    ) private var timeFormatRawValue = TimeFormat.twentyFourHour.rawValue

    @State private var selectedTab = WorkBalanceTab.today
    @State private var editTodayRequestID: UUID?
    @State private var workDaysRefreshRequestID: UUID?

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView(
                editRequestID: editTodayRequestID,
                refreshRequestID: workDaysRefreshRequestID,
                onWorkDayChanged: refreshWorkDays
            )
            .tabItem {
                Label {
                    Text(TodayLocalization.Today.title)
                } icon: {
                    Image(systemName: "clock")
                }
            }
            .tag(WorkBalanceTab.today)

            HistoryView(
                refreshRequestID: workDaysRefreshRequestID,
                onWorkDaysChanged: refreshWorkDays
            )
            .tabItem {
                Label {
                    Text(TodayLocalization.History.title)
                } icon: {
                    Image(systemName: "calendar")
                }
            }
            .tag(WorkBalanceTab.history)

            SettingsView(
                onAppLanguageChanged: updateAppLanguage,
                onTimeFormatChanged: updateTimeFormat
            )
                .tabItem {
                    Label {
                        Text(TodayLocalization.Settings.title)
                    } icon: {
                        Image(systemName: "gearshape")
                    }
                }
                .tag(WorkBalanceTab.settings)
        }
        .modifier(WorkBalanceTabNavigation())
        .environment(\.locale, timeFormat.locale(overriding: appLanguage.locale ?? .current))
        .onChange(of: appLanguageRawValue) { _, _ in
            refreshWorkDays()
        }
        .onOpenURL { url in
            guard url.scheme == "worktimebalance", url.host == "today", url.path == "/edit" else {
                return
            }

            selectedTab = .today
            editTodayRequestID = UUID()
        }
    }

    private var appLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageRawValue) ?? .system
    }

    private var timeFormat: TimeFormat {
        TimeFormat(rawValue: timeFormatRawValue) ?? .twentyFourHour
    }

    private func updateAppLanguage(_ language: AppLanguage) {
        appLanguageRawValue = language.rawValue
        refreshWorkDays()
    }

    private func updateTimeFormat(_ timeFormat: TimeFormat) {
        timeFormatRawValue = timeFormat.rawValue
        refreshWorkDays()
    }

    private func refreshWorkDays() {
        workDaysRefreshRequestID = UUID()
    }
}

#Preview {
    ContentView()
        .modelContainer(for: WorkDay.self, inMemory: true)
}
