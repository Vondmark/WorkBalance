import AppIntents
import SwiftData
import SwiftUI
import WidgetKit

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WorkBalanceWidgetEntry {
        WorkBalanceWidgetEntry.placeholder
    }

    func snapshot(for configuration: ConfigurationAppIntent, in context: Context) async -> WorkBalanceWidgetEntry {
        await WorkBalanceWidgetSnapshotLoader().entry()
    }

    func timeline(for configuration: ConfigurationAppIntent, in context: Context) async -> Timeline<WorkBalanceWidgetEntry> {
        let entry = await WorkBalanceWidgetSnapshotLoader().entry()
        let refreshDate = Calendar.current.date(byAdding: .minute, value: 15, to: entry.date) ?? entry.date
        return Timeline(entries: [entry], policy: .after(refreshDate))
    }
}

struct WorkBalanceWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WorkBalanceWidgetSnapshot

    static var placeholder: WorkBalanceWidgetEntry {
        atWorkPreview
    }

    static var atWorkPreview: WorkBalanceWidgetEntry {
        WorkBalanceWidgetEntry(
            date: Date(),
            snapshot: WorkBalanceWidgetSnapshot(
                statusKey: "widget.status.atWork",
                monthlyBalanceText: "+0h 15m",
                averageTimeAtWorkText: "8h 45m",
                recommendedLeaveTimeText: "5:15 PM"
            )
        )
    }

    static var checkInPreview: WorkBalanceWidgetEntry {
        WorkBalanceWidgetEntry(
            date: Date(),
            snapshot: WorkBalanceWidgetSnapshot(
                statusKey: "widget.status.checkIn",
                monthlyBalanceText: "+2h 41m",
                averageTimeAtWorkText: "9h 38m",
                recommendedLeaveTimeText: nil
            )
        )
    }
}

struct WorkBalanceWidgetSnapshot {
    let statusKey: String
    let monthlyBalanceText: String
    let averageTimeAtWorkText: String
    let recommendedLeaveTimeText: String?
}

struct WorkTimeBalanceWidgetExtensionEntryView: View {
    let entry: WorkBalanceWidgetEntry
    @Environment(\.widgetFamily) private var widgetFamily

    var body: some View {
        switch widgetFamily {
        case .systemMedium:
            MediumWorkBalanceWidgetView(entry: entry)
        default:
            SmallWorkBalanceWidgetView(entry: entry)
        }
    }
}

private struct SmallWorkBalanceWidgetView: View {
    private static let editTodayURL = URL(string: "worktimebalance://today/edit") ?? URL(fileURLWithPath: "/")

    let entry: WorkBalanceWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: verticalSpacing) {
            Text(LocalizedStringKey(entry.snapshot.statusKey))
                .font(titleFont)
                .lineLimit(2)
                .minimumScaleFactor(0.68)

            VStack(alignment: .leading, spacing: metricSpacing) {
                metric(
                    title: "widget.monthlyBalance",
                    value: entry.snapshot.monthlyBalanceText,
                    valueFont: metricValueFont
                )

                if let recommendedLeaveTimeText = entry.snapshot.recommendedLeaveTimeText {
                    metric(
                        title: "widget.recommendedLeaveTime",
                        value: recommendedLeaveTimeText,
                        valueFont: metricValueFont
                    )
                }
            }
            .layoutPriority(1)

            Spacer(minLength: showsRecommendedLeaveTime ? 2 : 0)

            HStack(spacing: buttonSpacing) {
                Button(intent: CheckInIntent()) {
                    SmallWidgetActionIcon(
                        systemImage: "play.fill",
                        size: actionButtonSize,
                        isProminent: true
                    )
                }
                .buttonStyle(.plain)

                Button(intent: CheckOutIntent()) {
                    SmallWidgetActionIcon(
                        systemImage: "stop.fill",
                        size: actionButtonSize
                    )
                }
                .buttonStyle(.plain)

                Link(destination: Self.editTodayURL) {
                    SmallWidgetActionIcon(
                        systemImage: "pencil",
                        size: actionButtonSize
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var showsRecommendedLeaveTime: Bool {
        entry.snapshot.recommendedLeaveTimeText != nil
    }

    private var titleFont: Font {
        showsRecommendedLeaveTime ? .title3.weight(.semibold) : .title2.weight(.semibold)
    }

    private var metricValueFont: Font {
        showsRecommendedLeaveTime ? .subheadline.weight(.semibold) : .headline.weight(.semibold)
    }

    private var verticalSpacing: CGFloat {
        showsRecommendedLeaveTime ? 7 : 10
    }

    private var metricSpacing: CGFloat {
        showsRecommendedLeaveTime ? 5 : 6
    }

    private var buttonSpacing: CGFloat {
        showsRecommendedLeaveTime ? 8 : 10
    }

    private var actionButtonSize: CGFloat {
        showsRecommendedLeaveTime ? 40 : 40
    }

    private func metric(title: LocalizedStringKey, value: String, valueFont: Font) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(value)
                .font(valueFont)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

private struct SmallWidgetActionIcon: View {
    let systemImage: String
    var size: CGFloat = 40
    var isProminent = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(isProminent ? Color.white : Color.accentColor)
            .frame(width: size, height: size)
            .background {
                Circle()
                    .fill(isProminent ? Color.accentColor : Color.accentColor.opacity(0.14))
            }
            .contentShape(Circle())
    }
}

private struct MediumWidgetActionLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isProminent = false

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(isProminent ? Color.white : Color.accentColor)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isProminent ? Color.accentColor : Color.accentColor.opacity(0.14))
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct MediumWorkBalanceWidgetView: View {
    private static let editTodayURL = URL(string: "worktimebalance://today/edit") ?? URL(fileURLWithPath: "/")

    let entry: WorkBalanceWidgetEntry

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(LocalizedStringKey(entry.snapshot.statusKey))
                    .font(.title2.weight(.semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)

                HStack(spacing: 16) {
                    metric(
                        title: "widget.monthlyBalance",
                        value: entry.snapshot.monthlyBalanceText
                    )

                    metric(
                        title: "widget.averageTimeAtWork",
                        value: entry.snapshot.averageTimeAtWorkText
                    )
                }

                if let recommendedLeaveTimeText = entry.snapshot.recommendedLeaveTimeText {
                    metric(
                        title: "widget.recommendedLeaveTime",
                        value: recommendedLeaveTimeText
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 10) {
                Button(intent: CheckInIntent()) {
                    MediumWidgetActionLabel(
                        title: "widget.checkIn",
                        systemImage: "play.fill",
                        isProminent: true
                    )
                }
                .buttonStyle(.plain)

                Button(intent: CheckOutIntent()) {
                    MediumWidgetActionLabel(
                        title: "widget.checkOut",
                        systemImage: "stop.fill"
                    )
                }
                .buttonStyle(.plain)
//
                Link(destination: Self.editTodayURL) {
                    MediumWidgetActionLabel(
                        title: "widget.edit",
                        systemImage: "pencil"
                    )
                }
                .buttonStyle(.plain)
            }
            .frame(width: 132)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func metric(title: LocalizedStringKey, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(value)
                .font(.headline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WorkTimeBalanceWidgetExtension: Widget {
    let kind: String = WorkBalanceWidgetKind.today

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: ConfigurationAppIntent.self, provider: Provider()) { entry in
            WorkTimeBalanceWidgetExtensionEntryView(entry: entry)
        }
        .configurationDisplayName("widget.configuration.displayName")
        .description("widget.configuration.description")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@MainActor
private struct WorkBalanceWidgetSnapshotLoader {
    private let calendar = Calendar.current
    private let settingsStore = AppSettingsStore()
    private let statisticsCalculator = StatisticsCalculator()
    private let workTimeCalculator = WorkTimeCalculator()

    func entry(date: Date = Date()) -> WorkBalanceWidgetEntry {
        WorkBalanceWidgetEntry(date: date, snapshot: snapshot(for: date))
    }

    private func snapshot(for date: Date) -> WorkBalanceWidgetSnapshot {
        do {
            let container = try WorkBalanceModelContainerFactory.makeSharedModelContainer()
            let modelContext = ModelContext(container)
            let repository = WorkDayRepository(modelContext: modelContext, calendar: calendar)
            let workDay = try repository.workDay(for: date)
            let workDays = try currentMonthWorkDays(for: date, repository: repository)

            return WorkBalanceWidgetSnapshot(
                statusKey: statusKey(for: workDay),
                monthlyBalanceText: formattedSignedDuration(statisticsCalculator.accumulatedBalance(
                    for: workDays,
                    standardDuration: settingsStore.standardWorkdayDuration
                )),
                averageTimeAtWorkText: formattedDuration(statisticsCalculator.averageTimeAtWork(for: workDays)),
                recommendedLeaveTimeText: recommendedLeaveTimeText(for: workDay)
            )
        } catch {
            return WorkBalanceWidgetSnapshot(
                statusKey: "widget.status.checkIn",
                monthlyBalanceText: formattedSignedDuration(0),
                averageTimeAtWorkText: formattedDuration(0),
                recommendedLeaveTimeText: nil
            )
        }
    }

    private func currentMonthWorkDays(for date: Date, repository: WorkDayRepository) throws -> [WorkDay] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: date) else {
            return []
        }

        return try repository.workDays(from: monthInterval.start, to: monthInterval.end)
    }

    private func statusKey(for workDay: WorkDay?) -> String {
        if workDay?.checkOut != nil {
            return "widget.status.leftWork"
        }

        if workDay?.checkIn != nil {
            return "widget.status.atWork"
        }

        return "widget.status.checkIn"
    }

    private func recommendedLeaveTimeText(for workDay: WorkDay?) -> String? {
        guard let workDay, workDay.checkOut == nil else {
            return nil
        }

        if workDay.isFlexibleDay {
            return workDay.flexibleDayEndTime.map(formattedTime)
        }

        guard let leaveTime = workTimeCalculator.recommendedLeaveTime(
                checkIn: workDay.checkIn,
                lunchBreakDuration: workDay.lunchBreakDuration,
                standardDuration: settingsStore.standardWorkdayDuration
        ) else {
            return nil
        }

        return formattedTime(leaveTime)
    }

    private func formattedSignedDuration(_ duration: TimeInterval) -> String {
        let sign: String
        if duration > 0 {
            sign = "+"
        } else if duration < 0 {
            sign = "-"
        } else {
            sign = ""
        }

        return sign + formattedDuration(abs(duration))
    }

    private func formattedDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        formatter.zeroFormattingBehavior = .pad

        var formatterCalendar = Calendar.current
        formatterCalendar.locale = settingsStore.appLanguage.locale ?? .current
        formatter.calendar = formatterCalendar

        return formatter.string(from: max(0, duration)) ?? ""
    }

    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        formatter.locale = settingsStore.appLanguage.locale ?? .current
        formatter.dateFormat = settingsStore.timeFormat.dateFormat
        return formatter.string(from: date)
    }
}

#Preview("At Work Small", as: .systemSmall) {
    WorkTimeBalanceWidgetExtension()
} timeline: {
    WorkBalanceWidgetEntry.atWorkPreview
}

#Preview("Check In Small", as: .systemSmall) {
    WorkTimeBalanceWidgetExtension()
} timeline: {
    WorkBalanceWidgetEntry.checkInPreview
}

#Preview("At Work Medium", as: .systemMedium) {
    WorkTimeBalanceWidgetExtension()
} timeline: {
    WorkBalanceWidgetEntry.atWorkPreview
}

#Preview("Check In Medium", as: .systemMedium) {
    WorkTimeBalanceWidgetExtension()
} timeline: {
    WorkBalanceWidgetEntry.checkInPreview
}
