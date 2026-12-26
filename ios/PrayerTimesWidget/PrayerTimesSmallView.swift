import SwiftUI
import WidgetKit

struct PrayerTimesSmallView: View {
    var entry: PrayerTimesEntry

    var body: some View {
        Group {
            if entry.isConfigured {
                configuredView
            } else {
                unconfiguredView
            }
        }
        .widgetURL(URL(string: "hisn://home"))
    }

    private var configuredView: some View {
        VStack(spacing: 1) {
            if !entry.hijriDate.isEmpty {
                Text(entry.hijriDate)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .padding(.bottom, 1)
            }

            ForEach(PrayerName.allCases, id: \.rawValue) { prayer in
                prayerRow(prayer)
                if prayer == .fajr, let sunrise = entry.sunrise {
                    row(entry.language == "ar" ? "الشروق" : "Sunrise", time: sunrise, isNext: false)
                }
            }
        }
        .padding(.horizontal, 4)
        .environment(\.layoutDirection, entry.language == "ar" ? .rightToLeft : .leftToRight)
    }

    private func prayerRow(_ prayer: PrayerName) -> some View {
        row(
            PrayerTimesProvider.prayerDisplayName(prayer, language: entry.language),
            time: entry.time(for: prayer),
            isNext: prayer == entry.nextPrayer
        )
    }

    private func row(_ name: String, time: Date, isNext: Bool) -> some View {
        HStack {
            Text(name)
                .font(.system(size: 12, weight: isNext ? .semibold : .regular))
                .foregroundColor(isNext ? .green : .primary)
            Spacer()
            Text(PrayerTimesProvider.formatTime(time, language: entry.language))
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(isNext ? .green : .secondary)
        }
        .padding(.horizontal, 6)
        .background(
            isNext
                ? RoundedRectangle(cornerRadius: 6).fill(Color.green.opacity(0.1))
                : RoundedRectangle(cornerRadius: 6).fill(Color.clear)
        )
    }

    private var unconfiguredView: some View {
        VStack(spacing: 4) {
            Image(systemName: "clock")
                .font(.system(size: 20))
                .foregroundColor(.secondary)
            Text("Open Hisn to set up\nprayer times")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}
