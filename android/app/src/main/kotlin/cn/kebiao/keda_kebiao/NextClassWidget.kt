package cn.kebiao.keda_kebiao

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

class NextClassWidget : AppWidgetProvider() {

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
        private fun heightOf(manager: AppWidgetManager, id: Int): Int =
            manager.getAppWidgetOptions(id)?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0) ?: 0

        fun updateAll(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(ComponentName(context, NextClassWidget::class.java))
                for (id in ids) {
                    manager.updateAppWidget(id, build(context, heightOf(manager, id)))
                }
            } catch (_: Exception) {
            }
        }

        fun build(context: Context, maxHeightDp: Int): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_next)
            val loggedIn = WidgetStore.isLoggedIn(context)
            val info = if (loggedIn) WidgetStore.currentOrNext(context) else null

            if (info == null) {
                views.setTextViewText(R.id.w_next_label, "下一节课")
                views.setTextViewText(R.id.w_next_name, if (loggedIn) "暂无课程安排" else "还没有课表")
                views.setTextViewText(R.id.w_next_meta, if (loggedIn) "打开 App 刷新课表" else "点按打开科大课表登录")
                views.setTextViewText(R.id.w_next_sub, if (loggedIn) "空闲中" else "未登录")
                views.setTextViewText(R.id.w_next_footer, "科大课表 · Prism UI")
                views.setViewVisibility(R.id.w_next_room_badge, View.GONE)
                views.setViewVisibility(R.id.w_next_count, View.GONE)
                views.setViewVisibility(R.id.w_next_sub, View.VISIBLE)
            } else {
                val now = LocalDateTime.now()
                val label = if (info.ongoing) "正在上课" else "${WidgetStore.dayLabel(info.date)}下一节"
                val target = if (info.ongoing) LocalDateTime.of(info.date, info.end) else LocalDateTime.of(info.date, info.start)
                val format = if (info.ongoing) "%s 后下课" else "%s 后上课"

                views.setTextViewText(R.id.w_next_label, label)
                views.setTextViewText(R.id.w_next_name, info.name)
                val timeStr = "${WidgetStore.dayLabel(info.date)} ${WidgetStore.hhmm(info.start)}–${WidgetStore.hhmm(info.end)}"
                views.setTextViewText(
                    R.id.w_next_meta,
                    if (info.teacher.isEmpty()) timeStr else "$timeStr  ·  ${info.teacher}"
                )

                if (info.location.isNotEmpty()) {
                    views.setTextViewText(R.id.w_next_room_badge, info.location)
                    views.setViewVisibility(R.id.w_next_room_badge, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.w_next_room_badge, View.GONE)
                }

                val targetMs = target.plusSeconds(5).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
                val base = SystemClock.elapsedRealtime() + (targetMs - System.currentTimeMillis())
                views.setChronometer(R.id.w_next_count, base, format, true)
                views.setBoolean(R.id.w_next_count, "setCountDown", true)
                views.setViewVisibility(R.id.w_next_count, View.VISIBLE)
                views.setViewVisibility(R.id.w_next_sub, View.GONE)

                val todayList = WidgetStore.dayCourses(context, LocalDate.now())
                val remaining = todayList.count { LocalDateTime.of(it.date, it.end).isAfter(now) }
                val footer = if (remaining > 0) "今天还剩 $remaining 节课" else "今天的课已全部结束"
                views.setTextViewText(R.id.w_next_footer, footer)
            }

            val effective = if (maxHeightDp > 0) maxHeightDp - 44 else 0
            val hideBottom = effective in 1 until 125
            views.setViewVisibility(R.id.w_next_divider, if (hideBottom) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.w_next_strip, if (hideBottom) View.GONE else View.VISIBLE)

            // Theme: frosted glass background + palette follows the in-app
            // appearance (themeMode + colorStyle from the widget snapshot).
            val pal = WidgetTheme.resolve(context)
            views.setInt(R.id.widget_next_root, "setBackgroundResource", pal.bgRes)
            views.setTextColor(R.id.w_next_label, pal.accent)
            views.setTextColor(R.id.w_next_name, pal.title)
            views.setTextColor(R.id.w_next_meta, pal.meta)
            views.setTextColor(R.id.w_next_footer, pal.sub)
            views.setTextColor(R.id.w_next_count, pal.pillSolidText)
            views.setTextColor(R.id.w_next_sub, pal.accentSoft)
            views.setTextColor(R.id.w_next_room_badge, pal.accentSoft)
            views.setInt(R.id.w_next_divider, "setBackgroundColor", pal.divider)
            views.tintBg(R.id.w_next_dot, pal.barTint)
            views.tintBg(R.id.w_next_count, pal.pillSolid)
            views.tintBg(R.id.w_next_sub, pal.pillTint)
            views.tintBg(R.id.w_next_room_badge, pal.pillTint)

            val open = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pi = PendingIntent.getActivity(
                context,
                4201,
                open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_next_root, pi)
            return views
        }
    }
}
