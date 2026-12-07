package cn.kebiao.keda_kebiao

import android.content.Context
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.format.DateTimeFormatter

data class WidgetCourse(
    val date: LocalDate,
    val name: String,
    val location: String,
    val teacher: String,
    val start: LocalTime,
    val end: LocalTime,
    val ongoing: Boolean = false
)

object WidgetStore {
    private val hmFmt = DateTimeFormatter.ofPattern("HH:mm")

    private fun readRoot(context: Context): JSONObject? {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("flutter.widget_snapshot", null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    fun isLoggedIn(context: Context): Boolean =
        readRoot(context)?.optBoolean("loggedIn", false) ?: false

    /** In-app appearance the widgets follow: (themeMode, colorStyle). */
    fun appearance(context: Context): Pair<String, String> {
        val root = readRoot(context) ?: return Pair("system", "vivid")
        val theme = root.optJSONObject("theme") ?: return Pair("system", "vivid")
        return Pair(theme.optString("mode", "system"), theme.optString("style", "vivid"))
    }

    fun dayCourses(context: Context, date: LocalDate): List<WidgetCourse> {
        val root = readRoot(context) ?: return emptyList()
        val days = root.optJSONObject("days") ?: return emptyList()
        val arr = days.optJSONArray(date.toString()) ?: return emptyList()
        val out = mutableListOf<WidgetCourse>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val start = try { LocalTime.parse(obj.optString("start", "08:00")) } catch (_: Exception) { continue }
            val end = try { LocalTime.parse(obj.optString("end", "09:40")) } catch (_: Exception) { continue }
            out.add(
                WidgetCourse(
                    date = date,
                    name = obj.optString("name", ""),
                    location = obj.optString("location", ""),
                    teacher = obj.optString("teacher", ""),
                    start = start,
                    end = end
                )
            )
        }
        return out.sortedBy { it.start }
    }

    fun currentOrNext(context: Context): WidgetCourse? {
        val now = LocalDateTime.now()
        val today = LocalDate.now()
        for (offset in 0 until 14) {
            val d = today.plusDays(offset.toLong())
            for (c in dayCourses(context, d)) {
                val endDt = LocalDateTime.of(d, c.end)
                if (endDt.isAfter(now)) {
                    val startDt = LocalDateTime.of(d, c.start)
                    return c.copy(ongoing = !now.isBefore(startDt))
                }
            }
        }
        return null
    }

    fun dayLabel(date: LocalDate): String {
        val today = LocalDate.now()
        return when (date) {
            today -> "今天"
            today.plusDays(1) -> "明天"
            today.plusDays(2) -> "后天"
            else -> "${date.monthValue}月${date.dayOfMonth}日"
        }
    }

    fun hhmm(t: LocalTime): String = t.format(hmFmt)
}
