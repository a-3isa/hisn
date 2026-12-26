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
    var sunrise: Date? = nil // Informational; nil until the app has synced it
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
            sunrise: now,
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
        var dates: Set<Date> = []

        // Near-term minute granularity keeps the countdown live for the next hour.
        for minuteOffset in 0..<60 {
            dates.insert(Calendar.current.date(byAdding: .minute, value: minuteOffset, to: now) ?? now)
        }

        // Anchor an entry exactly at each upcoming prayer boundary so the highlight
        // flips on time regardless of WidgetKit's reload budget (the freeze fix).
        let base = makeEntry(at: now)
        if base.isConfigured {
            for boundary in [base.fajr, base.dhuhr, base.asr, base.maghrib, base.isha] where boundary > now {
                dates.insert(boundary)
                dates.insert(boundary.addingTimeInterval(1))
            }
        }

        let entries = dates.sorted().map { makeEntry(at: $0) }

        // Still reload hourly so freshly written times / next-day data are picked up.
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 60, to: now) ?? now
        completion(Timeline(entries: entries, policy: .after(nextUpdate)))
    }

    private func makeEntry(at date: Date) -> PrayerTimesEntry {
        guard let defaults = UserDefaults(suiteName: appGroupId) else {
            return PrayerTimesEntry.unconfigured()
        }

        let enabled = defaults.bool(forKey: "widget_prayer_enabled")
        let todayFajrMs = defaults.integer(forKey: "widget_prayer_fajr")
        guard enabled, todayFajrMs > 0 else {
            return PrayerTimesEntry.unconfigured()
        }

        func saved(_ key: String) -> Date? {
            let ms = defaults.integer(forKey: key)
            return ms > 0 ? Date(timeIntervalSince1970: Double(ms) / 1000.0) : nil
        }

        var times: [(PrayerName, Date)] = PrayerName.allCases.map {
            ($0, saved("widget_prayer_\($0.rawValue)") ?? .distantPast)
        }
        var sunrise = saved("widget_prayer_sunrise")

        // Today's times are used up. The "next" values mix days (they are only as fresh as
        // the last app launch), so move them all onto one day: this one, else tomorrow.
        if !times.contains(where: { $0.1 > date }) {
            let source: [(PrayerName, Date)] = times.map {
                ($0.0, saved("widget_prayer_next_\($0.0.rawValue)") ?? $0.1)
            }
            let sunriseSource = saved("widget_prayer_next_sunrise") ?? sunrise
            for dayOffset in 0...1 {
                times = source.map { ($0.0, Self.move($0.1, toDayOf: date, plus: dayOffset)) }
                // High-latitude Isha can fall after midnight.
                if times[4].1 < times[3].1 {
                    times[4].1 = Self.move(source[4].1, toDayOf: date, plus: dayOffset + 1)
                }
                sunrise = sunriseSource.map { Self.move($0, toDayOf: date, plus: dayOffset) }
                if times.contains(where: { $0.1 > date }) { break }
            }
        }

        let fajr = times[0].1
        let dhuhr = times[1].1
        let asr = times[2].1
        let maghrib = times[3].1
        let isha = times[4].1

        let nextPrayer = times.first(where: { $0.1 > date })?.0
        let language = defaults.string(forKey: "widget_prayer_language") ?? "ar"

        var countdown = ""
        if let next = nextPrayer, let nextTime = times.first(where: { $0.0 == next })?.1 {
            let diff = nextTime.timeIntervalSince(date)
            if diff > 0 {
                let totalMinutes = Int(diff / 60)
                let hours = totalMinutes / 60
                let minutes = totalMinutes % 60
                let raw = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
                countdown = Self.localizeDigits(raw, language: language)
            }
        }

        let hijriDate = Self.localizeDigits(Self.hijriDateString(language: language), language: language)

        return PrayerTimesEntry(
            date: date,
            fajr: fajr, dhuhr: dhuhr, asr: asr, maghrib: maghrib, isha: isha,
            sunrise: sunrise,
            nextPrayer: nextPrayer, countdown: countdown,
            hijriDate: hijriDate,
            language: language, isConfigured: true
        )
    }

    /// Same clock time as `time`, on the local day `days` after `day`.
    private static func move(_ time: Date, toDayOf day: Date, plus days: Int) -> Date {
        let calendar = Calendar.current
        let clock = calendar.dateComponents([.hour, .minute, .second], from: time)
        let target = calendar.date(byAdding: .day, value: days, to: day) ?? day
        return calendar.date(
            bySettingHour: clock.hour ?? 0, minute: clock.minute ?? 0, second: clock.second ?? 0, of: target
        ) ?? time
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
        return localizeDigits(formatter.string(from: date), language: language)
    }

    static func localizeDigits(_ text: String, language: String) -> String {
        guard language == "ar" else { return text }
        let arabicDigits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
        return text.map { c -> String in
            if c.isNumber, let i = Int(String(c)), i >= 0, i <= 9 {
                return arabicDigits[i]
            }
            return String(c)
        }.joined()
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
