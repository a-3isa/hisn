import WidgetKit
import SwiftUI

enum PrayerName: String, CaseIterable {
    case fajr, dhuhr, asr, maghrib, isha
}

struct PrayerTimesEntry: TimelineEntry {
    let date: Date
    let fajr: Date
    let dhuhr: Date
    let asr: Date
    let maghrib: Date
    let isha: Date
    let nextPrayer: PrayerName?
    let countdown: String
    let hijriDate: String
    let language: String
    let isConfigured: Bool

    func time(for prayer: PrayerName) -> Date {
        switch prayer {
        case .fajr: return fajr
        case .dhuhr: return dhuhr
        case .asr: return asr
        case .maghrib: return maghrib
        case .isha: return isha
        }
    }

    static func placeholder() -> PrayerTimesEntry {
        let now = Date()
        return PrayerTimesEntry(
            date: now,
            fajr: now, dhuhr: now, asr: now, maghrib: now, isha: now,
            nextPrayer: .dhuhr, countdown: "2h 15m",
            hijriDate: "1 Ramadan 1447",
            language: "ar", isConfigured: true
        )
    }

    static func unconfigured() -> PrayerTimesEntry {
        let now = Date()
        return PrayerTimesEntry(
            date: now,
            fajr: now, dhuhr: now, asr: now, maghrib: now, isha: now,
            nextPrayer: nil, countdown: "",
            hijriDate: "",
            language: "ar", isConfigured: false
        )
    }
}

struct PrayerTimesProvider: TimelineProvider {
    private let appGroupId = "group.com.ahmed.hisn"

    func placeholder(in context: Context) -> PrayerTimesEntry {
        PrayerTimesEntry.placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerTimesEntry) -> Void) {
        completion(context.isPreview ? PrayerTimesEntry.placeholder() : makeEntry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerTimesEntry>) -> Void) {
        let now = Date()
        var entries: [PrayerTimesEntry] = []

        for minuteOffset in 0..<60 {
            let entryDate = Calendar.current.date(byAdding: .minute, value: minuteOffset, to: now) ?? now
            entries.append(makeEntry(at: entryDate))
        }

        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 60, to: now) ?? now
        completion(Timeline(entries: entries, policy: .after(nextUpdate)))
    }

    private func makeEntry(at date: Date) -> PrayerTimesEntry {
        guard let defaults = UserDefaults(suiteName: appGroupId) else {
            return PrayerTimesEntry.unconfigured()
        }

        let enabled = defaults.bool(forKey: "widget_prayer_enabled")
        let fajrMs = defaults.integer(forKey: "widget_prayer_fajr")
        guard enabled, fajrMs > 0 else {
            return PrayerTimesEntry.unconfigured()
        }

        let fajr = Date(timeIntervalSince1970: Double(fajrMs) / 1000.0)
        let dhuhr = Date(timeIntervalSince1970: Double(defaults.integer(forKey: "widget_prayer_dhuhr")) / 1000.0)
        let asr = Date(timeIntervalSince1970: Double(defaults.integer(forKey: "widget_prayer_asr")) / 1000.0)
        let maghrib = Date(timeIntervalSince1970: Double(defaults.integer(forKey: "widget_prayer_maghrib")) / 1000.0)
        let isha = Date(timeIntervalSince1970: Double(defaults.integer(forKey: "widget_prayer_isha")) / 1000.0)
        let language = defaults.string(forKey: "widget_prayer_language") ?? "ar"

        let times: [(PrayerName, Date)] = [
            (.fajr, fajr), (.dhuhr, dhuhr), (.asr, asr), (.maghrib, maghrib), (.isha, isha)
        ]
        let nextPrayer = times.first(where: { $0.1 > date })?.0

        var countdown = ""
        if let next = nextPrayer, let nextTime = times.first(where: { $0.0 == next })?.1 {
            let diff = nextTime.timeIntervalSince(date)
            if diff > 0 {
                let totalMinutes = Int(diff / 60)
                let hours = totalMinutes / 60
                let minutes = totalMinutes % 60
                countdown = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
            }
        }

        let hijriDate = Self.hijriDateString(language: language)

        return PrayerTimesEntry(
            date: date,
            fajr: fajr, dhuhr: dhuhr, asr: asr, maghrib: maghrib, isha: isha,
            nextPrayer: nextPrayer, countdown: countdown,
            hijriDate: hijriDate,
            language: language, isConfigured: true
        )
    }

    static func hijriDateString(language: String) -> String {
        let calendar = Calendar(identifier: .islamicUmmAlQura)
        let locale = language == "ar" ? Locale(identifier: "ar") : Locale(identifier: "en")
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        formatter.dateFormat = "d MMMM yyyy"
        return formatter.string(from: Date())
    }

    static func prayerDisplayName(_ prayer: PrayerName, language: String) -> String {
        if language == "ar" {
            switch prayer {
            case .fajr: return "الفجر"
            case .dhuhr: return "الظهر"
            case .asr: return "العصر"
            case .maghrib: return "المغرب"
            case .isha: return "العشاء"
            }
        } else {
            switch prayer {
            case .fajr: return "Fajr"
            case .dhuhr: return "Dhuhr"
            case .asr: return "Asr"
            case .maghrib: return "Maghrib"
            case .isha: return "Isha"
            }
        }
    }

    static func formatTime(_ date: Date, language: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        formatter.locale = language == "ar" ? Locale(identifier: "ar") : Locale(identifier: "en")
        return formatter.string(from: date)
    }
}

struct PrayerTimesWidget: Widget {
    let kind: String = "PrayerTimesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerTimesProvider()) { entry in
            if #available(iOSApplicationExtension 17.0, *) {
                PrayerTimesWidgetEntryView(entry: entry)
                    .containerBackground(.background, for: .widget)
            } else {
                PrayerTimesWidgetEntryView(entry: entry)
                    .padding()
                    .background()
            }
        }
        .configurationDisplayName("Prayer Times")
        .description("Today's prayer times with next prayer countdown")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct PrayerTimesWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: PrayerTimesEntry

    var body: some View {
        if family == .systemMedium {
            PrayerTimesMediumView(entry: entry)
        } else {
            PrayerTimesSmallView(entry: entry)
        }
    }
}
