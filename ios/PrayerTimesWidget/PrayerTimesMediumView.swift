import SwiftUI
import WidgetKit

struct PrayerTimesMediumView: View {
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
        VStack(spacing: 2) {
            if !entry.hijriDate.isEmpty {
                Text(entry.hijriDate)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(.bottom, 1)
            }

            ForEach(PrayerName.allCases, id: \.rawValue) { prayer in
                prayerRow(prayer)
            }

            if let nextPrayer = entry.nextPrayer, !entry.countdown.isEmpty {
                let name = PrayerTimesProvider.prayerDisplayName(nextPrayer, language: entry.language)
                Text("\(name) · \(entry.countdown)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.green)
                    .padding(.top, 1)
            }
        }
        .padding(.horizontal, 4)
        .environment(\.layoutDirection, entry.language == "ar" ? .rightToLeft : .leftToRight)
    }

    private func prayerRow(_ prayer: PrayerName) -> some View {
        let isNext = prayer == entry.nextPrayer
        return HStack {
            Text(PrayerTimesProvider.prayerDisplayName(prayer, language: entry.language))
                .font(.system(size: 13, weight: isNext ? .semibold : .regular))
                .foregroundColor(isNext ? .green : .primary)
            Spacer()
            Text(PrayerTimesProvider.formatTime(entry.time(for: prayer), language: entry.language))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(isNext ? .green : .secondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            isNext
                ? RoundedRectangle(cornerRadius: 6).fill(Color.green.opacity(0.1))
                : RoundedRectangle(cornerRadius: 6).fill(Color.clear)
        )
    }

    private var unconfiguredView: some View {
        VStack(spacing: 4) {
            Image(systemName: "clock")
                .font(.system(size: 22))
                .foregroundColor(.secondary)
            Text("Open Hisn to set up prayer times")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}
