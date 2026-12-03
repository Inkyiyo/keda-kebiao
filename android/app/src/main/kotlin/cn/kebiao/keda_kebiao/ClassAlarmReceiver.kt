package cn.kebiao.keda_kebiao

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ClassAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED -> {
                ClassAlarmScheduler.reschedule(context)
                NextClassWidget.updateAll(context)
                TodayWidget.updateAll(context)
            }
            ClassAlarmScheduler.ACTION_FIRE -> {
                val isWake = intent.getBooleanExtra("isWake", false)
                val name = intent.getStringExtra("courseName") ?: "课程"
                val loc = intent.getStringExtra("location") ?: ""
                val time = intent.getStringExtra("classTime") ?: ""
                ClassAlarmScheduler.postNotification(context, isWake, name, loc, time)
                // Chain schedule the next alarm
                ClassAlarmScheduler.reschedule(context)
            }
        }
    }
}
