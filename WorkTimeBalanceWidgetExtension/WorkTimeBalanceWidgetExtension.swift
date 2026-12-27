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
                status: .atWork,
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
                status: .checkIn,
                monthlyBalanceText: "+2h 41m",
                averageTimeAtWorkText: "9h 38m",
                recommendedLeaveTimeText: nil
            )
        )
    }
}

enum WorkBalanceWidgetStatus {
    case checkIn
    case atWork
    case leftWork

    init(workDay: WorkDay?) {
        if workDay?.checkOut != nil {
            self = .leftWork
        } else if workDay?.checkIn != nil {
            self = .atWork
        } else {
            self = .checkIn
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .checkIn: "widget.status.checkIn"
        case .atWork: "widget.status.atWork"
        case .leftWork: "widget.status.leftWork"
        }
    }
}

struct WorkBalanceWidgetSnapshot {
    let status: WorkBalanceWidgetStatus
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
    let entry: WorkBalanceWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: verticalSpacing) {
            Text(entry.snapshot.status.title)
                .font(titleFont)
                .lineLimit(showsRecommendedLeaveTime ? 1 : 2)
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

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                WidgetActions(status: entry.snapshot.status)
            }
            .layoutPriority(1)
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
        showsRecommendedLeaveTime ? 4 : 10
    }

    private var metricSpacing: CGFloat {
        showsRecommendedLeaveTime ? 5 : 6
    }

    private func metric(title: LocalizedStringKey, value: String, valueFont: Font) -> some View {
        let layout = showsRecommendedLeaveTime
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 2))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 2))

        return layout {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            if showsRecommendedLeaveTime {
                Spacer(minLength: 0)
            }

            Text(value)
                .font(valueFont)
                .layoutPriority(1)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

private struct WidgetActions: View {
    private static let editTodayURL = URL(string: "worktimebalance://today/edit") ?? URL(fileURLWithPath: "/")

    let status: WorkBalanceWidgetStatus
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch status {
        case .checkIn:
            Button(intent: CheckInIntent()) {
                actionLabel("widget.checkIn", systemImage: "play.fill", prominent: true)
            }
            .buttonStyle(.plain)
        case .atWork:
            Button(intent: CheckOutIntent()) {
                actionLabel("widget.checkOut", systemImage: "stop.fill", prominent: true)
            }
            .buttonStyle(.plain)
        case .leftWork:
            EmptyView()
        }

        Link(destination: Self.editTodayURL) {
            actionLabel("widget.edit", systemImage: "pencil", prominent: status == .leftWork)
        }
        .buttonStyle(.plain)
    }

    private func actionLabel(_ title: LocalizedStringKey, systemImage: String, prominent: Bool) -> some View {
        let small = family == .systemSmall
        let fixedWidth: CGFloat? = small && !prominent ? 40 : nil
        let minimumHeight: CGFloat
        if small {
            minimumHeight = prominent ? 48 : 40
        } else {
            minimumHeight = prominent ? 76 : 44
        }
        let shape = RoundedRectangle(cornerRadius: small ? minimumHeight / 2 : 16, style: .continuous)
        return Group {
            if small {
                Label(title, systemImage: systemImage)
                    .labelStyle(.iconOnly)
            } else {
                Label(title, systemImage: systemImage)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(prominent ? Color.white : Color.accentColor)
        .frame(maxWidth: .infinity, minHeight: minimumHeight)
        .frame(width: fixedWidth)
        .background(prominent ? Color.accentColor : Color.accentColor.opacity(0.14), in: shape)
        .contentShape(shape)
    }
}

private struct MediumWorkBalanceWidgetView: View {
    let entry: WorkBalanceWidgetEntry

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(entry.snapshot.status.title)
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
                WidgetActions(status: entry.snapshot.status)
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
                status: WorkBalanceWidgetStatus(workDay: workDay),
                monthlyBalanceText: formattedSignedDuration(statisticsCalculator.accumulatedBalance(
                    for: workDays,
                    standardDuration: settingsStore.standardWorkdayDuration
                )),
                averageTimeAtWorkText: formattedDuration(statisticsCalculator.averageTimeAtWork(for: workDays)),
                recommendedLeaveTimeText: recommendedLeaveTimeText(for: workDay)
            )
        } catch {
            return WorkBalanceWidgetSnapshot(
                status: .checkIn,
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
