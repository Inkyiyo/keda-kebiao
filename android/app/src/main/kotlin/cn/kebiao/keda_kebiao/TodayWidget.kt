package cn.kebiao.keda_kebiao

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.time.LocalDate
import java.time.LocalDateTime

class TodayWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            manager.updateAppWidget(id, build(context, heightOf(manager, id)))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        manager.updateAppWidget(
            appWidgetId,
            build(context, newOptions.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0))
        )
    }

    companion object {
        private const val ROW_H = 54
        private const val CHROME = 68
        private const val FOOTER_H = 38
        private const val LAUNCHER_RESERVE = 44

        private fun heightOf(manager: AppWidgetManager, id: Int): Int =
            manager.getAppWidgetOptions(id)?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0) ?: 0

        fun updateAll(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(ComponentName(context, TodayWidget::class.java))
                for (id in ids) {
                    manager.updateAppWidget(id, build(context, heightOf(manager, id)))
                }
            } catch (_: Exception) {
            }
        }

        fun build(context: Context, reportedHeightDp: Int): RemoteViews {
            val maxHeightDp = if (reportedHeightDp > 0) maxOf(0, reportedHeightDp - LAUNCHER_RESERVE) else 0
            val views = RemoteViews(context.packageName, R.layout.widget_today)
            // Theme follows the in-app appearance (themeMode + colorStyle
            // from the widget snapshot); resolved once per build.
            val pal = WidgetTheme.resolve(context)
            val loggedIn = WidgetStore.isLoggedIn(context)
            val today = LocalDate.now()
            val weekNames = arrayOf("星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日")

            views.setTextViewText(R.id.w_today_day_num, today.dayOfMonth.toString().padStart(2, '0'))
            views.setTextViewText(
                R.id.w_today_date,
                "${today.monthValue}月 · ${weekNames[today.dayOfWeek.value - 1]}"
            )

            val list = if (loggedIn) WidgetStore.dayCourses(context, today) else emptyList()
            views.setTextViewText(
                R.id.w_today_badge,
                if (list.isEmpty()) "今日无课" else "今日 ${list.size} 节"
            )
            views.removeAllViews(R.id.w_today_rows)

            val tomorrow = if (loggedIn) WidgetStore.dayCourses(context, today.plusDays(1)) else emptyList()
            views.setTextViewText(
                R.id.w_today_footer,
                if (tomorrow.isEmpty()) {
                    "明日安排 · 没有课，好好休息"
                } else {
                    val first = tomorrow.first()
                    "明日首课  ${WidgetStore.hhmm(first.start)} ${first.name}" +
                        if (first.location.isEmpty()) "" else " · ${first.location}"
                }
            )

            if (list.isEmpty()) {
                views.setViewVisibility(R.id.w_today_empty, View.VISIBLE)
                views.setTextViewText(R.id.w_today_empty, if (loggedIn) "今天没有课 🎉" else "点按打开科大课表登录")
                views.setViewVisibility(R.id.w_today_footer, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.w_today_empty, View.GONE)
                val total = list.size
                var showFooter = true
                var fit = if (maxHeightDp > 0) maxOf(1, (maxHeightDp - CHROME - FOOTER_H) / ROW_H) else total
                if (total > fit) {
                    showFooter = false
                    fit = if (maxHeightDp > 0) maxOf(1, (maxHeightDp - CHROME) / ROW_H) else total
                }
                views.setViewVisibility(R.id.w_today_footer, if (showFooter) View.VISIBLE else View.GONE)

                val courseRows = minOf(total, maxOf(1, fit))
                val now = LocalDateTime.now()
                val highlight = list.indexOfFirst { LocalDateTime.of(it.date, it.end).isAfter(now) }

                for (i in 0 until courseRows) {
                    val item = list[i]
                    val row = RemoteViews(context.packageName, R.layout.widget_row)
                    row.setTextViewText(R.id.w_row_time, WidgetStore.hhmm(item.start))
                    row.setTextViewText(R.id.w_row_name, item.name)
                    val sub = "${WidgetStore.hhmm(item.end)} 下课" +
                        if (item.teacher.isEmpty()) "" else " · ${item.teacher}"
                    row.setTextViewText(R.id.w_row_sub, sub)
                    row.setTextViewText(R.id.w_row_loc, item.location)
                    row.tintBg(R.id.w_row_card, pal.cardTint)
                    row.tintBg(R.id.w_row_time, pal.pillTint)
                    row.setTextColor(R.id.w_row_time, pal.accentSoft)
                    row.setTextColor(R.id.w_row_name, if (i == highlight) pal.accent else pal.title)
                    row.setTextColor(R.id.w_row_sub, pal.meta)
                    row.setTextColor(R.id.w_row_loc, pal.sub)
                    views.addView(R.id.w_today_rows, row)
                }
            }

            // Theme: frosted glass background + palette follows the in-app
            // appearance (themeMode + colorStyle from the widget snapshot).
            views.setInt(R.id.widget_today_root, "setBackgroundResource", pal.bgRes)
            views.setTextColor(R.id.w_today_day_num, pal.accent)
            views.setTextColor(R.id.w_today_date, pal.title)
            views.setTextColor(R.id.w_today_subtitle, pal.meta)
            views.setTextColor(R.id.w_today_badge, pal.accentSoft)
            views.setTextColor(R.id.w_today_empty, pal.meta)
            views.setTextColor(R.id.w_today_footer, pal.accentSoft)
            views.tintBg(R.id.w_today_badge, pal.pillTint)
            views.tintBg(R.id.w_today_footer, pal.pillTint)
            views.tintBg(R.id.w_today_empty, pal.cardTint)

            val open = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pi = PendingIntent.getActivity(
                context,
                4202,
                open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_today_root, pi)
            return views
        }
    }
}
