package com.ahmed.hisn

import com.ahmed.hisn.PrayerTimesWidgetUtils.Prayer
import com.ahmed.hisn.PrayerTimesWidgetUtils.PrayerTimes
import java.util.Calendar
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PrayerTimesWidgetUtilsTest {
    private fun at(day: Int, hour: Int, minute: Int = 0): Long =
        Calendar.getInstance().apply {
            clear()
            set(2026, Calendar.JANUARY, day, hour, minute)
        }.timeInMillis

    private fun day(d: Int) =
        PrayerTimes(at(d, 5), at(d, 12), at(d, 15), at(d, 18), at(d, 20), sunrise = at(d, 6, 30))

    private fun nextAt(now: Long, today: PrayerTimes, next: PrayerTimes): Pair<Prayer?, PrayerTimes> {
        val times = PrayerTimesWidgetUtils.resolveTimes(today, next, now)!!.times
        return PrayerTimesWidgetUtils.getNextPrayer(times, now) to times
    }

    @Test
    fun `advances past Fajr the day after the app was last opened`() {
        // Fajr's alarm has fired on day 2, so only its entry has moved to day 3.
        val next = day(2).copy(fajr = at(3, 5))
        val (prayer, times) = nextAt(at(2, 9), day(1), next)
        assertEquals(Prayer.DHUHR, prayer)
        assertEquals(day(2), times)
    }

    @Test
    fun `keeps advancing when nothing has been synced for days`() {
        assertEquals(Prayer.ASR to day(9), nextAt(at(9, 13), day(1), day(2)))
        assertEquals(Prayer.FAJR to day(10), nextAt(at(9, 21), day(1), day(2)))
    }

    @Test
    fun `uses todays times while a prayer remains`() {
        assertEquals(Prayer.ISHA to day(1), nextAt(at(1, 19), day(1), day(2)))
    }

    @Test
    fun `keeps Isha after midnight behind Maghrib`() {
        val late = day(2).copy(isha = at(3, 0, 30))
        val (prayer, times) = nextAt(at(5, 22), day(1), late)
        assertEquals(Prayer.ISHA, prayer)
        assertEquals(at(6, 0, 30), times.isha)
    }

    @Test
    fun `returns null when nothing was ever synced`() {
        val none = PrayerTimes(0, 0, 0, 0, 0)
        assertNull(PrayerTimesWidgetUtils.resolveTimes(none, none, at(1, 9)))
    }
}
