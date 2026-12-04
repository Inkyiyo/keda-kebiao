package cn.kebiao.keda_kebiao

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.provider.AlarmClock
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

data class AlarmPlan(
    val triggerAt: LocalDateTime,
    val classAt: LocalDateTime,
    val courseName: String,
    val location: String
)

object ClassAlarmScheduler {
    const val ACTION_FIRE = "cn.kebiao.keda_kebiao.CLASS_ALARM_FIRE"
    const val CH_WAKE = "kebiao_wake_alarm"
    const val CH_REMIND = "kebiao_class_remind"
    private const val REQ_WAKE = 4101
    private const val REQ_REMIND = 4102
    private const val PREF_META = "kebiao_native_meta"
    private const val KEY_SYS_ALARM_STAMP = "sys_alarm_stamp"
    private const val KEY_SYS_ALARM_MSG = "sys_alarm_msg"

    @Volatile
    var appForeground: Boolean = false

    private fun readSnapshot(context: Context): JSONObject? {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("flutter.widget_snapshot", null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    fun ensureChannels(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

        val wakeChannel = NotificationChannel(
            CH_WAKE,
            "早课叫醒闹钟",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "上午第一节课前自动响铃叫醒"
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 600, 300, 600, 300, 800)
            val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            setSound(
                alarmUri,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }

        val remindChannel = NotificationChannel(
            CH_REMIND,
            "课前提醒通知",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "上课前推送课程名、时间与教室"
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }

        nm.createNotificationChannel(wakeChannel)
        nm.createNotificationChannel(remindChannel)
    }

    fun findNext(context: Context, morningWake: Boolean): AlarmPlan? {
        val root = readSnapshot(context) ?: return null
        val loggedIn = root.optBoolean("loggedIn", false)
        val isDemo = root.optBoolean("demo", false)
        if (!loggedIn || isDemo) return null

        val reminders = root.optJSONObject("reminders") ?: return null
        val enabled = if (morningWake) {
            reminders.optBoolean("wakeEnabled", false)
        } else {
            reminders.optBoolean("remindEnabled", false)
        }
        if (!enabled) return null

        val leadMin = if (morningWake) {
            reminders.optInt("wakeLeadMinutes", 55)
        } else {
            reminders.optInt("remindLeadMinutes", 30)
        }
        val remindAll = reminders.optBoolean("remindAllClasses", false)

        val now = LocalDateTime.now()
        val today = LocalDate.now()

        for (offset in 0 until 14) {
            val d = today.plusDays(offset.toLong())
            val courses = WidgetStore.dayCourses(context, d)
            if (courses.isEmpty()) continue

            val filtered = courses.filter { c ->
                val isMorning = c.start.hour < 12
                if (morningWake) isMorning
                else (remindAll || !isMorning)
            }
            if (filtered.isEmpty()) continue

            val candidates = if (morningWake || !remindAll) filtered.take(1) else filtered
            for (c in candidates) {
                val classAt = LocalDateTime.of(d, c.start)
                val triggerAt = classAt.minusMinutes(leadMin.toLong())
                if (triggerAt.isAfter(now)) {
                    return AlarmPlan(
                        triggerAt = triggerAt,
                        classAt = classAt,
                        courseName = c.name,
                        location = c.location
                    )
                }
            }
        }
        return null
    }

    fun describe(plan: AlarmPlan?): String {
        if (plan == null) return ""
        val day = WidgetStore.dayLabel(plan.classAt.toLocalDate())
        val tStr = WidgetStore.hhmm(plan.triggerAt.toLocalTime())
        val cStr = WidgetStore.hhmm(plan.classAt.toLocalTime())
        return "$day $tStr · ${plan.courseName}（$cStr 上课）"
    }

    fun reschedule(context: Context): Map<String, String> {
        ensureChannels(context)
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        val wakePlan = findNext(context, morningWake = true)
        val remindPlan = findNext(context, morningWake = false)

        if (am != null) {
            armOrCancel(context, am, REQ_WAKE, true, wakePlan)
            armOrCancel(context, am, REQ_REMIND, false, remindPlan)
        }
        syncSystemWake(context, wakePlan)
        return mapOf(
            "nextWake" to describe(wakePlan),
            "nextRemind" to describe(remindPlan)
        )
    }

    fun syncSystemWake(context: Context, cachedPlan: AlarmPlan? = null) {
        if (!appForeground) return
        val wakePlan = cachedPlan ?: findNext(context, morningWake = true)
        val prefs = context.getSharedPreferences(PREF_META, Context.MODE_PRIVATE)
        val prevStamp = prefs.getString(KEY_SYS_ALARM_STAMP, null)
        val prevMsg = prefs.getString(KEY_SYS_ALARM_MSG, null)

        if (wakePlan == null) {
            if (!prevMsg.isNullOrEmpty()) {
                dismissSystemAlarm(context, prevMsg)
                prefs.edit().remove(KEY_SYS_ALARM_STAMP).remove(KEY_SYS_ALARM_MSG).apply()
            }
            return
        }

        val stamp = "${wakePlan.triggerAt.toLocalDate()}_${wakePlan.triggerAt.hour}:${wakePlan.triggerAt.minute}_${wakePlan.courseName}"
        if (stamp == prevStamp) return

        if (!prevMsg.isNullOrEmpty()) {
            dismissSystemAlarm(context, prevMsg)
        }

        val msg = "早课 · ${wakePlan.courseName} (${WidgetStore.hhmm(wakePlan.classAt.toLocalTime())})"
        val ok = setSystemAlarm(
            context = context,
            hour = wakePlan.triggerAt.hour,
            minute = wakePlan.triggerAt.minute,
            message = msg,
            skipUi = true
        )
        if (ok) {
            prefs.edit()
                .putString(KEY_SYS_ALARM_STAMP, stamp)
                .putString(KEY_SYS_ALARM_MSG, msg)
                .apply()
        }
    }

    fun testSystemAlarm(context: Context): String {
        val target = LocalDateTime.now().plusMinutes(2)
        val hhmm = WidgetStore.hhmm(target.toLocalTime())
        val ok = setSystemAlarm(
            context = context,
            hour = target.hour,
            minute = target.minute,
            message = "科大课表测试闹钟",
            skipUi = false
        )
        return if (ok) {
            "已调用系统时钟设置 $hhmm 测试闹钟"
        } else {
            "未找到系统时钟应用，无法设置闹钟"
        }
    }

    private fun setSystemAlarm(
        context: Context,
        hour: Int,
        minute: Int,
        message: String,
        skipUi: Boolean
    ): Boolean {
        val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
            putExtra(AlarmClock.EXTRA_HOUR, hour)
            putExtra(AlarmClock.EXTRA_MINUTES, minute)
            putExtra(AlarmClock.EXTRA_MESSAGE, message)
            putExtra(AlarmClock.EXTRA_VIBRATE, true)
            putExtra(AlarmClock.EXTRA_SKIP_UI, skipUi)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            if (intent.resolveActivity(context.packageManager) != null) {
                context.startActivity(intent)
                true
            } else {
                // Some OEM ROMs hide package resolution even with <queries>; try directly
                context.startActivity(intent)
                true
            }
        } catch (_: Exception) {
            if (skipUi) {
                try {
                    intent.putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                    context.startActivity(intent)
                    true
                } catch (_: Exception) {
                    false
                }
            } else {
                false
            }
        }
    }

    private fun dismissSystemAlarm(context: Context, message: String) {
        try {
            val intent = Intent(AlarmClock.ACTION_DISMISS_ALARM).apply {
                putExtra(AlarmClock.EXTRA_ALARM_SEARCH_MODE, AlarmClock.ALARM_SEARCH_MODE_LABEL)
                putExtra(AlarmClock.EXTRA_MESSAGE, message)
                putExtra(AlarmClock.EXTRA_SKIP_UI, true)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (intent.resolveActivity(context.packageManager) != null) {
                context.startActivity(intent)
            }
        } catch (_: Exception) {
        }
    }

    private fun armOrCancel(
        context: Context,
        am: AlarmManager,
        reqCode: Int,
        isWake: Boolean,
        plan: AlarmPlan?
    ) {
        val existing = buildPendingIntent(context, reqCode, isWake, null)
        am.cancel(existing)
        existing.cancel()

        if (plan == null) return
        val triggerMs = plan.triggerAt.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val firePi = buildPendingIntent(context, reqCode, isWake, plan)
        val showIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val showPi = PendingIntent.getActivity(
            context,
            reqCode + 100,
            showIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // setAlarmClock wakes Doze mode reliably and works without special exact-alarm grant
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(triggerMs, showPi), firePi)
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMs, firePi)
        }
    }

    private fun buildPendingIntent(
        context: Context,
        reqCode: Int,
        isWake: Boolean,
        plan: AlarmPlan?
    ): PendingIntent {
        val intent = Intent(context, ClassAlarmReceiver::class.java).apply {
            action = ACTION_FIRE
            putExtra("isWake", isWake)
            if (plan != null) {
                putExtra("courseName", plan.courseName)
                putExtra("location", plan.location)
                putExtra("classTime", WidgetStore.hhmm(plan.classAt.toLocalTime()))
            }
        }
        return PendingIntent.getBroadcast(
            context,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun postNotification(
        context: Context,
        isWake: Boolean,
        courseName: String,
        location: String,
        classTime: String
    ) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(
            context,
            if (isWake) 4301 else 4302,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val title = if (isWake) "早课叫醒 · $courseName" else "即将上课 · $courseName"
        val locPart = if (location.isEmpty()) "" else " · $location"
        val text = "$classTime 上课$locPart"

        val notif = Notification.Builder(context, if (isWake) CH_WAKE else CH_REMIND)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setCategory(if (isWake) Notification.CATEGORY_ALARM else Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()

        nm.notify(if (isWake) 9101 else 9102, notif)
    }
}
