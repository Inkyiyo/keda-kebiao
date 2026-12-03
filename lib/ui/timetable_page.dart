import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/schedule_engine.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import 'glyphs.dart';
import 'widgets.dart';

const _courseHues = <double>[215, 158, 28, 342, 268, 192, 134, 14, 46, 304];

Color _courseColor(String name, bool dark, {double? customHue, required bool isBg}) {
  final hue = customHue ??
      _courseHues[name.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) % 10000) % _courseHues.length];
  if (dark) {
    return isBg
        ? HSLColor.fromAHSL(0.82, hue, 0.42, 0.23).toColor()
        : HSLColor.fromAHSL(1, hue, 0.80, 0.86).toColor();
  }
  return isBg
      ? HSLColor.fromAHSL(1, hue, 0.65, 0.93).toColor()
      : HSLColor.fromAHSL(1, hue, 0.50, 0.26).toColor();
}

class TimetablePage extends ConsumerWidget {
  const TimetablePage({super.key});

  static const double _rowHeight = 58;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    final colors = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final schedule = state.currentSchedule;
    final sections = buildSections();
    final todayIso = formatIsoDate(DateTime.now());

    return PrismScaffold(
      bar: prismBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '第 ${state.selectedWeek} 周',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (state.selectedWeek == state.currentWeek) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: ShapeDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  shape: AppShape.full,
                ),
                child: Text(
                  '本周',
                  style: AppTextStyle.caption2
                      .of(context, emphasized: true)
                      .copyWith(color: colors.primary),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TonalButtonGroup(
            size: TonalButtonSize.compact,
            children: [
              IconButton(
                onPressed: state.selectedWeek > 1
                    ? () => ref.read(appProvider.notifier).loadWeek(state.selectedWeek - 1)
                    : null,
                icon: const GlyphIcon(Glyphs.chevronBack, size: 17),
              ),
              IconButton(
                onPressed: state.selectedWeek < state.activeTerm.totalWeeks
                    ? () => ref.read(appProvider.notifier).loadWeek(state.selectedWeek + 1)
                    : null,
                icon: const GlyphIcon(Glyphs.chevronForward, size: 17),
              ),
              IconButton(
                onPressed: () => _openEditor(
                  context,
                  ref,
                  weekday: 1,
                  start: 1,
                  end: 2,
                  weekRule: '${state.selectedWeek}',
                ),
                icon: const GlyphIcon(KebiaoGlyphs.plus, size: 17),
              ),
              IconButton(
                onPressed: () {
                  ref.read(appProvider.notifier).loadWeek(state.selectedWeek, force: true);
                  ref.read(appProvider.notifier).prefetchAllWeeks(force: true);
                },
                icon: const GlyphIcon(KebiaoGlyphs.refresh, size: 16),
              ),
            ],
          ),
        ],
      ),
      // Put weekday strip in PrismScaffold.headerBuilder so it sits cleanly below status bar & AppBar!
      headerBuilder: schedule == null
          ? null
          : (ctx) => Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                child: _WeekdayHeader(days: schedule.days, todayIso: todayIso),
              ),
      body: schedule == null
          ? (state.error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Card(
                      radius: AppCorner.xl,
                      padding: const EdgeInsets.all(20),
                      inert: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            state.error!,
                            textAlign: TextAlign.center,
                            style: AppTextStyle.subheadline
                                .of(context)
                                .copyWith(color: colors.error),
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed: () =>
                                ref.read(appProvider.notifier).loadWeek(null, force: true),
                            child: const Text('重新加载课表'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : const Center(child: ActivityIndicator.page()))
          : GestureDetector(
              onHorizontalDragEnd: (details) {
                final v = details.primaryVelocity ?? 0;
                if (v < -300 && state.selectedWeek < state.activeTerm.totalWeeks) {
                  ref.read(appProvider.notifier).loadWeek(state.selectedWeek + 1);
                } else if (v > 300 && state.selectedWeek > 1) {
                  ref.read(appProvider.notifier).loadWeek(state.selectedWeek - 1);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(bottom: BottomInsetScope.of(context) + 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Time axis
                      SizedBox(
                        width: 42,
                        child: Column(
                          children: [
                            for (final sec in sections)
                              SizedBox(
                                height: _rowHeight,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${sec.index}',
                                      style: AppTextStyle.caption1
                                          .of(context, emphasized: true)
                                          .copyWith(color: colors.onSurface),
                                    ),
                                    Text(
                                      sec.start,
                                      style: AppTextStyle.caption2
                                          .of(context)
                                          .copyWith(color: colors.onSurfaceVariant, fontSize: 9.5),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      // 7 day columns
                      for (final day in schedule.days.take(7))
                        Expanded(
                          child: SizedBox(
                            height: _rowHeight * sections.length,
                            child: Stack(
                              children: [
                                Column(
                                  children: [
                                    for (final sec in sections)
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _openEditor(
                                          context,
                                          ref,
                                          weekday: day.dayIndex,
                                          start: sec.index,
                                          end: (sec.index + 1).clamp(1, 12),
                                          weekRule: '${state.selectedWeek}',
                                        ),
                                        child: Container(
                                          height: _rowHeight,
                                          decoration: BoxDecoration(
                                            color: day.date == todayIso
                                                ? colors.primary.withValues(alpha: 0.04)
                                                : null,
                                            border: Border(
                                              bottom: BorderSide(
                                                color: (sec.index == 4 || sec.index == 8)
                                                    ? colors.primary.withValues(alpha: 0.25)
                                                    : colors.outlineVariant.withValues(alpha: 0.35),
                                                width: (sec.index == 4 || sec.index == 8) ? 1.5 : 0.6,
                                              ),
                                              left: BorderSide(
                                                color: colors.outlineVariant.withValues(alpha: 0.25),
                                                width: 0.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                for (final c in day.courses)
                                  Positioned(
                                    top: (c.start - 1) * _rowHeight + 2,
                                    left: 2,
                                    right: 2,
                                    height: (c.end - c.start + 1) * _rowHeight - 4,
                                    child: GestureDetector(
                                      onTap: () => _openDetail(
                                          context, ref, c, sections, state.selectedWeek),
                                      child: Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: ShapeDecoration(
                                          color: _courseColor(c.name, isDark,
                                              customHue: c.colorHue, isBg: true),
                                          shape: AppShape.all(10),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              c.name,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyle.caption1
                                                  .of(context, emphasized: true)
                                                  .copyWith(
                                                    fontSize: 11,
                                                    height: 1.2,
                                                    color: _courseColor(c.name, isDark,
                                                        customHue: c.colorHue, isBg: false),
                                                  ),
                                            ),
                                            if (c.location.isNotEmpty)
                                              Text(
                                                c.location,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyle.caption2.of(context).copyWith(
                                                      fontSize: 9.5,
                                                      height: 1.15,
                                                      color: _courseColor(c.name, isDark,
                                                              customHue: c.colorHue, isBg: false)
                                                          .withValues(alpha: 0.82),
                                                    ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  void _openDetail(
    BuildContext context,
    WidgetRef ref,
    Course course,
    List<SectionTime> sections,
    int week,
  ) {
    final s = sections[(course.start - 1).clamp(0, sections.length - 1)];
    final e = sections[(course.end - 1).clamp(0, sections.length - 1)];

    showFormSheet<void>(
      context: context,
      builder: (sheetCtx) => PrismScaffold(
        bar: prismBar(
          title: Text(course.name),
          actions: [
            IconButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              icon: const GlyphIcon(Glyphs.close, size: 18),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                radius: AppCorner.xl,
                inert: true,
                child: Column(
                  children: [
                    ListRow(
                      title: const Text('时间'),
                      trailing: Text('周${weekdayLabels[course.weekday - 1]} ${s.start}–${e.end}'),
                    ),
                    ListRow(
                      title: const Text('节次'),
                      trailing: Text('第 ${course.start}–${course.end} 节'),
                    ),
                    ListRow(
                      title: const Text('教室'),
                      trailing: Text(course.location.isEmpty ? '未填写' : course.location),
                    ),
                    ListRow(
                      title: const Text('教师'),
                      trailing: Text(course.teacher.isEmpty ? '未填写' : course.teacher),
                    ),
                    ListRow(
                      title: const Text('周次'),
                      trailing: Text(course.weeks.isEmpty ? '第 $week 周' : course.weeks),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _openEditor(
                          context,
                          ref,
                          existing: course,
                          weekday: course.weekday,
                          start: course.start,
                          end: course.end,
                          weekRule: course.source == CourseSource.custom ? course.weeks : '$week',
                        );
                      },
                      child: Text(course.source == CourseSource.custom ? '编辑课程' : '调课 / 修改'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () async {
                      Navigator.of(sheetCtx).pop();
                      if (course.source == CourseSource.custom) {
                        await ref.read(appProvider.notifier).deleteOverlay(course.id);
                      } else {
                        await ref.read(appProvider.notifier).saveOverlay(
                              CourseOverlay(
                                id: 'hide_${course.id}_$week',
                                termId: ref.read(appProvider).activeTerm.id,
                                action: OverlayAction.hide,
                                targetCourseId: course.id,
                                weekRule: '$week',
                                weekday: course.weekday,
                              ),
                            );
                      }
                      if (context.mounted) {
                        BannerHost.maybeOf(context)?.show(
                          course.source == CourseSource.custom ? '已删除自定义课程' : '已隐藏本周该课程',
                          level: BannerLevel.info,
                        );
                      }
                    },
                    child: Text(course.source == CourseSource.custom ? '删除' : '本周隐藏'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEditor(
    BuildContext context,
    WidgetRef ref, {
    Course? existing,
    required int weekday,
    required int start,
    required int end,
    required String weekRule,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final locCtrl = TextEditingController(text: existing?.location ?? '');
    final teacherCtrl = TextEditingController(text: existing?.teacher ?? '');
    final weekCtrl = TextEditingController(text: weekRule);
    var selDay = weekday;
    var selStart = start;
    var selEnd = end;

    showFormSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => PrismScaffold(
          bar: prismBar(
            title: Text(existing == null ? '添加自定义课程' : '调课 / 编辑'),
            actions: [
              IconButton(
                onPressed: () => Navigator.of(sheetCtx).pop(),
                icon: const GlyphIcon(Glyphs.close, size: 18),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  radius: AppCorner.xl,
                  padding: const EdgeInsets.all(14),
                  inert: true,
                  child: Column(
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(hintText: '课程名称（例如：算法竞赛训练）'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: locCtrl,
                        decoration: const InputDecoration(hintText: '教室 / 地点（如 八教 302）'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: teacherCtrl,
                        decoration: const InputDecoration(hintText: '教师（可选）'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: weekCtrl,
                        decoration: const InputDecoration(
                          hintText: '生效周次（如 1-16、3-15|单、12）',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedControl<int>(
                  segments: [
                    for (var i = 0; i < 7; i++) (i + 1, '周${weekdayLabels[i]}'),
                  ],
                  value: selDay,
                  onChanged: (v) => setModalState(() => selDay = v),
                ),
                const SizedBox(height: 12),
                Card(
                  radius: AppCorner.xl,
                  inert: true,
                  child: ListRow(
                    title: Text('节次：第 $selStart–$selEnd 节'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: selStart > 1
                              ? () => setModalState(() {
                                    selStart--;
                                    if (selEnd < selStart) selEnd = selStart;
                                  })
                              : null,
                          child: const Text('早一节'),
                        ),
                        TextButton(
                          onPressed: selEnd < 12
                              ? () => setModalState(() => selEnd++)
                              : null,
                          child: const Text('+1节'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final termId = ref.read(appProvider).activeTerm.id;
                    final isEditOfficial =
                        existing != null && existing.source != CourseSource.custom;
                    await ref.read(appProvider.notifier).saveOverlay(
                          CourseOverlay(
                            id: existing?.source == CourseSource.custom
                                ? existing!.id
                                : 'ov_${DateTime.now().millisecondsSinceEpoch}',
                            termId: termId,
                            action: isEditOfficial ? OverlayAction.edit : OverlayAction.add,
                            targetCourseId: isEditOfficial ? existing.id : null,
                            weekRule: weekCtrl.text.trim().isEmpty ? '1-16' : weekCtrl.text.trim(),
                            weekday: selDay,
                            name: nameCtrl.text.trim(),
                            teacher: teacherCtrl.text.trim(),
                            location: locCtrl.text.trim(),
                            start: selStart,
                            end: selEnd,
                          ),
                        );
                    if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                    if (context.mounted) {
                      BannerHost.maybeOf(context)?.show('课表已更新', level: BannerLevel.success);
                    }
                  },
                  child: const Text('保存修改'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader({required this.days, required this.todayIso});

  final List<DaySchedule> days;
  final String todayIso;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Row(
      children: [
        SizedBox(
          width: 42,
          child: Center(
            child: Text(
              '节次',
              style: AppTextStyle.caption2.of(context).copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        ),
        for (final day in days.take(7))
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: day.date == todayIso
                  ? ShapeDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      shape: AppShape.all(10),
                    )
                  : null,
              child: Column(
                children: [
                  Text(
                    '周${day.weekday}',
                    style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(
                          color: day.date == todayIso ? colors.primary : colors.onSurface,
                        ),
                  ),
                  if (day.date.length >= 10)
                    Text(
                      day.date.substring(5).replaceFirst('-', '/'),
                      style: AppTextStyle.caption2.of(context).copyWith(
                            fontSize: 10,
                            color: day.date == todayIso ? colors.primary : colors.onSurfaceVariant,
                          ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
