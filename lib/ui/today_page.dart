import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/schedule_engine.dart';
import '../providers/app_provider.dart';
import 'glyphs.dart';
import 'widgets.dart';

class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    final colors = context.colorScheme;
    final sections = buildSections();
    final schedule = state.currentSchedule;
    final todayIso = formatIsoDate(DateTime.now());
    final todayDay = schedule?.days.where((d) => d.date == todayIso).firstOrNull;
    final upcoming = schedule != null ? getUpcomingClass(schedule, sections) : null;

    return PrismScaffold(
      bar: prismBar(
        title: const Text('今日日程'),
        actions: [
          if (schedule != null)
            TextButton(
              onPressed: () {
                final ics = exportToIcs(
                  schedule,
                  sections,
                  name: '科大课表 - ${state.activeTerm.name}',
                );
                Clipboard.setData(ClipboardData(text: ics));
                BannerHost.maybeOf(context)?.show(
                  '已复制本周 .ics 日历内容到剪贴板',
                  level: BannerLevel.success,
                );
              },
              child: const Text('导出 .ics'),
            ),
        ],
      ),
      body: Builder(
        builder: (bodyCtx) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(bodyCtx).top + 8,
            16,
            BottomInsetScope.of(bodyCtx) + 28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: ShapeDecoration(
                  color: colors.primary,
                  shape: AppShape.all(AppCorner.xl),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '$todayIso · 第 ${state.currentWeek} 周',
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(bodyCtx)
                                .copyWith(color: colors.onPrimary.withValues(alpha: 0.85)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: ShapeDecoration(
                            color: colors.onPrimary.withValues(alpha: 0.16),
                            shape: AppShape.full,
                          ),
                          child: Text(
                            upcoming?.status == 'ongoing'
                                ? '正在上课'
                                : upcoming?.status == 'upcoming'
                                    ? '${upcoming!.minutesDelta} 分钟后上课'
                                    : '今日课程已结束',
                            style: AppTextStyle.caption2
                                .of(bodyCtx, emphasized: true)
                                .copyWith(color: colors.onPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (upcoming?.course != null) ...[
                      Text(
                        upcoming!.course!.name,
                        style: AppTextStyle.title2
                            .of(bodyCtx, emphasized: true)
                            .copyWith(color: colors.onPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${upcoming.startTime}–${upcoming.endTime} · '
                        '${upcoming.course!.location.isEmpty ? "教室待定" : upcoming.course!.location}'
                        '${upcoming.course!.teacher.isEmpty ? "" : " · ${upcoming.course!.teacher}"}',
                        style: AppTextStyle.subheadline
                            .of(bodyCtx)
                            .copyWith(color: colors.onPrimary.withValues(alpha: 0.9)),
                      ),
                      if (upcoming.status == 'ongoing' && upcoming.progress != null) ...[
                        const SizedBox(height: 14),
                        LinearProgressIndicator(value: upcoming.progress!),
                      ],
                    ] else ...[
                      Text(
                        '今天没有待上课程',
                        style: AppTextStyle.title3
                            .of(bodyCtx, emphasized: true)
                            .copyWith(color: colors.onPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '好好休息，或在「周课表」提前查看明天的安排。',
                        style: AppTextStyle.footnote
                            .of(bodyCtx)
                            .copyWith(color: colors.onPrimary.withValues(alpha: 0.82)),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              InfoHeader(
                info: Info(
                  label: '今日时间线（${todayDay?.courses.length ?? 0} 门）',
                  glyph: KebiaoGlyphs.clock,
                ),
              ),
              if (todayDay == null || todayDay.courses.isEmpty)
                Card(
                  radius: AppCorner.xl,
                  padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                  inert: true,
                  child: Center(
                    child: Text(
                      '今天没有安排课程',
                      style: AppTextStyle.subheadline
                          .of(bodyCtx)
                          .copyWith(color: colors.onSurfaceVariant),
                    ),
                  ),
                )
              else
                Card(
                  radius: AppCorner.xl,
                  inert: true,
                  child: Column(
                    children: [
                      for (final c in todayDay.courses)
                        ListRow(
                          leading: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                sections[(c.start - 1).clamp(0, sections.length - 1)].start,
                                style: AppTextStyle.caption1
                                    .of(bodyCtx, emphasized: true)
                                    .copyWith(color: colors.primary),
                              ),
                              Text(
                                sections[(c.end - 1).clamp(0, sections.length - 1)].end,
                                style: AppTextStyle.caption2
                                    .of(bodyCtx)
                                    .copyWith(color: colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                          title: Text(c.name),
                          subtitle: Text(
                            '${c.location.isEmpty ? "未知教室" : c.location}'
                            '${c.teacher.isEmpty ? "" : " · ${c.teacher}"}',
                          ),
                          trailing: Text('第 ${c.start}–${c.end} 节'),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              const InfoHeader(
                info: Info(label: '提醒与闹钟状态', glyph: KebiaoGlyphs.bell),
              ),
              Card(
                radius: AppCorner.xl,
                inert: true,
                child: Column(
                  children: [
                    ListRow(
                      title: const Text('早课自动叫醒'),
                      subtitle: Text(
                        state.reminders.wakeEnabled
                            ? '提前 ${state.reminders.wakeLeadMinutes} 分钟触发'
                            : '已关闭',
                      ),
                      trailing: Text(state.reminders.wakeEnabled ? '开启' : '关闭'),
                    ),
                    ListRow(
                      title: const Text('课前提醒通知'),
                      subtitle: Text(
                        state.reminders.remindEnabled
                            ? '提前 ${state.reminders.remindLeadMinutes} 分钟（${state.reminders.remindAllClasses ? "每节课前" : "下午首节"}）'
                            : '已关闭',
                      ),
                      trailing: Text(state.reminders.remindEnabled ? '开启' : '关闭'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
