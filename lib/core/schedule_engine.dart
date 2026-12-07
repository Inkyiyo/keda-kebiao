import '../models/models.dart';
import 'parser.dart';

String formatIsoDate(DateTime dt) =>
    '${dt.year.toString().padLeft(4, '0')}-'
    '${dt.month.toString().padLeft(2, '0')}-'
    '${dt.day.toString().padLeft(2, '0')}';

DateTime? parseIsoDate(String iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

List<SectionTime> buildSections() => [
      for (var i = 0; i < defaultSections.length; i++)
        SectionTime(index: i + 1, start: defaultSections[i].$1, end: defaultSections[i].$2),
    ];

String getDemoTermStart([DateTime? today]) {
  final now = today ?? DateTime.now();
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final start = monday.subtract(const Duration(days: 7 * 11));
  return formatIsoDate(start);
}

int computeTodayWeek(String termStartIso, int totalWeeks, [DateTime? now]) {
  final start = parseIsoDate(termStartIso);
  if (start == null) return 1;
  final d = now ?? DateTime.now();
  final today = DateTime(d.year, d.month, d.day);
  final week = today.difference(start).inDays ~/ 7 + 1;
  return week.clamp(1, totalWeeks);
}

bool matchesWeekRule(String? rule, int week) {
  if (rule == null || rule.trim().isEmpty || rule.trim() == '*') return true;
  final segments = rule.split(RegExp(r'[,，、]')).map((e) => e.trim()).where((e) => e.isNotEmpty);
  for (final seg in segments) {
    final isOdd = seg.contains('单');
    final isEven = seg.contains('双');
    final clean = seg.replaceAll(RegExp(r'\|.*$'), '').replaceAll(RegExp(r'[^0-9\-~]'), '');
    final parts = (clean.contains('-') ? clean.split('-') : clean.split('~'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) continue;
    final lo = int.tryParse(parts[0]) ?? 0;
    final hi = parts.length >= 2 ? (int.tryParse(parts[1]) ?? lo) : lo;
    if (week >= lo && week <= hi) {
      if (isOdd && week.isEven) continue;
      if (isEven && week.isOdd) continue;
      return true;
    }
  }
  return false;
}

const _demoCourses = <(String, String, String, int, int, int, String)>[
  ('高等数学 A(2)', '刘建平', '十教 205', 1, 3, 4, '1-16'),
  ('数据结构', '陈 立', '八教 302', 1, 5, 6, '1-16'),
  ('形势与政策(四)', '何 嘉', '七教 102', 1, 9, 10, '1-8'),
  ('大学物理 B(1)', '王慧敏', '九教 101', 2, 1, 2, '1-16'),
  ('离散数学', '赵明月', '十教 401', 2, 3, 4, '1-16'),
  ('计算机网络', '罗 毅', '八教 405', 2, 7, 8, '1-16'),
  ('高等数学 A(2)', '刘建平', '十教 205', 3, 1, 2, '1-16'),
  ('大学英语(三)', '李 静', '外语楼 208', 3, 5, 6, '1-16'),
  ('大学生心理健康教育', '邓 琳', '十教 306', 3, 9, 10, '2-14|双'),
  ('数字逻辑', '孙 浩', '九教 207', 4, 1, 2, '1-16'),
  ('数据结构', '陈 立', '八教 302', 4, 3, 4, '1-16'),
  ('大学物理 B(1)', '王慧敏', '九教 101', 4, 5, 6, '1-16'),
  ('军事理论(线上)', '张 岩', '', 4, 9, 10, '1-8'),
  ('中国近现代史纲要', '何 嘉', '七教 101', 5, 1, 2, '1-12'),
  ('体育(三)', '周 强', '第二田径场', 5, 3, 4, '1-16'),
  ('大学英语(三)', '李 静', '外语楼 208', 5, 5, 6, '1-16'),
  ('数据结构实验', '陈 立', '计算中心 B302', 5, 7, 8, '3-15|单'),
  ('程序设计实践', '陈 立', '计算中心 A201', 6, 1, 4, '5-18'),
  ('认识实习', '罗 毅', '八教 报告厅', 7, 5, 6, '17-18'),
];

WeekSchedule buildDemoWeek(int week, String termStartIso) {
  final start = parseIsoDate(termStartIso) ?? DateTime.now();
  final days = <DaySchedule>[];
  for (var offset = 0; offset < 7; offset++) {
    final wd = offset + 1;
    final date = DateTime(start.year, start.month, start.day + (week - 1) * 7 + offset);
    final list = <Course>[];
    for (final (name, teacher, loc, day, s, e, rule) in _demoCourses) {
      if (day != wd || !matchesWeekRule(rule, week)) continue;
      list.add(Course(
        id: makeCourseId(wd, s, name, loc),
        name: name,
        teacher: teacher,
        location: loc,
        start: s,
        end: e,
        weeks: rule.split('|').first,
        weekday: wd,
      ));
    }
    list.sort((a, b) => a.start.compareTo(b.start));
    days.add(DaySchedule(
      date: formatIsoDate(date),
      weekday: weekdayLabels[offset],
      dayIndex: wd,
      courses: list,
    ));
  }
  return WeekSchedule(week: week, days: days);
}

WeekSchedule applyOverlays(WeekSchedule base, List<CourseOverlay> overlays, String termId) {
  final active = overlays.where((o) => o.termId == termId && matchesWeekRule(o.weekRule, base.week)).toList();
  if (active.isEmpty) return base;

  final hidden = <String>{};
  final edits = <String, CourseOverlay>{};
  final additions = <CourseOverlay>[];
  for (final ov in active) {
    if (ov.action == OverlayAction.hide && ov.targetCourseId != null) {
      hidden.add(ov.targetCourseId!);
    } else if (ov.action == OverlayAction.edit && ov.targetCourseId != null) {
      edits[ov.targetCourseId!] = ov;
    } else if (ov.action == OverlayAction.add) {
      additions.add(ov);
    }
  }

  final buckets = List.generate(base.days.length, (_) => <Course>[]);
  for (final day in base.days) {
    for (final c in day.courses) {
      if (hidden.contains(c.id)) continue;
      final edit = edits[c.id];
      if (edit != null) {
        final targetWd = (edit.weekday).clamp(1, buckets.length);
        buckets[targetWd - 1].add(c.copyWith(
          name: edit.name ?? c.name,
          teacher: edit.teacher ?? c.teacher,
          location: edit.location ?? c.location,
          start: edit.start ?? c.start,
          end: edit.end ?? c.end,
          weekday: targetWd,
          colorHue: edit.colorHue ?? c.colorHue,
          note: edit.note ?? c.note,
          source: CourseSource.edited,
        ));
      } else {
        buckets[day.dayIndex - 1].add(c);
      }
    }
  }

  for (final add in additions) {
    if (add.name == null || add.name!.isEmpty) continue;
    final wd = add.weekday.clamp(1, buckets.length);
    buckets[wd - 1].add(Course(
      id: add.id,
      name: add.name!,
      teacher: add.teacher ?? '',
      location: add.location ?? '',
      start: add.start ?? 1,
      end: add.end ?? 2,
      weeks: add.weekRule,
      weekday: wd,
      source: CourseSource.custom,
      colorHue: add.colorHue,
      note: add.note,
    ));
  }

  final days = <DaySchedule>[];
  for (var i = 0; i < base.days.length; i++) {
    final list = buckets[i]..sort((a, b) => a.start.compareTo(b.start));
    days.add(DaySchedule(
      date: base.days[i].date,
      weekday: base.days[i].weekday,
      dayIndex: base.days[i].dayIndex,
      courses: list,
    ));
  }
  return WeekSchedule(week: base.week, days: days);
}

class UpcomingClass {
  const UpcomingClass({
    required this.status,
    this.course,
    this.startTime,
    this.endTime,
    this.minutesDelta,
    this.progress,
  });

  final String status; // 'ongoing' | 'upcoming' | 'finished'
  final Course? course;
  final String? startTime;
  final String? endTime;
  final int? minutesDelta;
  final double? progress;
}

int _toMin(String hhmm) {
  final p = hhmm.split(':');
  return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
}

UpcomingClass getUpcomingClass(WeekSchedule schedule, List<SectionTime> sections, [DateTime? now]) {
  final t = now ?? DateTime.now();
  final todayIso = formatIsoDate(t);
  final nowMin = t.hour * 60 + t.minute;

  final today = schedule.days.where((d) => d.date == todayIso).firstOrNull;
  if (today == null || today.courses.isEmpty) {
    return const UpcomingClass(status: 'finished');
  }

  for (final c in today.courses) {
    final s = sections[(c.start - 1).clamp(0, sections.length - 1)];
    final e = sections[(c.end - 1).clamp(0, sections.length - 1)];
    final sMin = _toMin(s.start);
    final eMin = _toMin(e.end);
    if (nowMin >= sMin && nowMin <= eMin) {
      return UpcomingClass(
        status: 'ongoing',
        course: c,
        startTime: s.start,
        endTime: e.end,
        minutesDelta: eMin - nowMin,
        progress: ((nowMin - sMin) / (eMin - sMin).clamp(1, 9999)).clamp(0.0, 1.0),
      );
    }
    if (nowMin < sMin) {
      return UpcomingClass(
        status: 'upcoming',
        course: c,
        startTime: s.start,
        endTime: e.end,
        minutesDelta: sMin - nowMin,
      );
    }
  }
  return const UpcomingClass(status: 'finished');
}

String exportToIcs(WeekSchedule schedule, List<SectionTime> sections, {String name = '科大课表'}) {
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Keda Kebiao Flutter PrismUI//HNUST//ZH',
    'X-WR-CALNAME:$name',
  ];
  for (final day in schedule.days) {
    if (day.date.isEmpty) continue;
    final compact = day.date.replaceAll('-', '');
    for (final c in day.courses) {
      final s = sections[(c.start - 1).clamp(0, sections.length - 1)];
      final e = sections[(c.end - 1).clamp(0, sections.length - 1)];
      lines.addAll([
        'BEGIN:VEVENT',
        'UID:${c.id}-w${schedule.week}@hnust',
        'DTSTART;TZID=Asia/Shanghai:${compact}T${s.start.replaceAll(':', '')}00',
        'DTEND;TZID=Asia/Shanghai:${compact}T${e.end.replaceAll(':', '')}00',
        'SUMMARY:${c.name}',
        if (c.location.isNotEmpty) 'LOCATION:${c.location}',
        'DESCRIPTION:第${schedule.week}周 第${c.start}-${c.end}节 ${c.teacher}',
        'END:VEVENT',
      ]);
    }
  }
  lines.add('END:VCALENDAR');
  return lines.join('\r\n');
}


class CourseStat {
  const CourseStat({
    required this.name,
    required this.teachers,
    required this.slots,
    required this.weekCount,
    required this.totalSections,
    required this.doneSections,
    required this.totalTimes,
    required this.doneTimes,
    required this.remainingDates,
    required this.isCustom,
  });

  final String name;
  final List<String> teachers;
  final List<String> slots;
  final int weekCount;
  final int totalSections;
  final int doneSections;
  final int totalTimes;
  final int doneTimes;
  final List<String> remainingDates; // e.g. ["12/10", "12/17"]
  final bool isCustom;

  int get remainingSections => (totalSections - doneSections).clamp(0, totalSections);
  int get remainingTimes => (totalTimes - doneTimes).clamp(0, totalTimes);
  double get progress => totalTimes > 0 ? (doneTimes / totalTimes).clamp(0.0, 1.0) : 0;
}

List<CourseStat> aggregateCourseStats(
  Iterable<WeekSchedule> weeks,
  List<SectionTime> sections, [
  DateTime? now,
]) {
  final current = now ?? DateTime.now();
  final byName = <String, _StatAcc>{};

  for (final w in weeks) {
    for (final day in w.days) {
      final dayDate = parseIsoDate(day.date);
      for (final c in day.courses) {
        final acc = byName.putIfAbsent(c.name, () => _StatAcc(c.name));
        acc.weeks.add(w.week);
        if (c.source == CourseSource.custom) acc.isCustom = true;
        if (c.teacher.isNotEmpty) {
          for (final t in c.teacher.split(RegExp(r'\s*/\s*'))) {
            if (t.isNotEmpty) acc.teachers.add(t);
          }
        }
        final slotText =
            '周${weekdayLabels[(c.weekday - 1).clamp(0, 6)]} ${c.start}${c.end != c.start ? "-${c.end}" : ""}节'
            '${c.location.isEmpty ? "" : " · ${c.location}"}';
        acc.slots.add(slotText);

        final secCount = (c.end - c.start + 1).clamp(1, 12);
        acc.totalSections += secCount;
        // 学校每种课一次连上两节：另按「次」统计（一次 = 两节），与 v1.0.21 一致。
        final meetings = (secCount / 2).round().clamp(1, 12);
        acc.totalTimes += meetings;

        var isPast = false;
        if (dayDate != null) {
          final endSec = sections[(c.end - 1).clamp(0, sections.length - 1)];
          final p = endSec.end.split(':');
          final endDt = DateTime(
            dayDate.year,
            dayDate.month,
            dayDate.day,
            int.tryParse(p[0]) ?? 23,
            int.tryParse(p[1]) ?? 59,
          );
          if (endDt.isBefore(current)) {
            isPast = true;
          } else {
            final label = '${dayDate.month}/${dayDate.day}';
            acc.remainingDateKeys.add((dayDate.millisecondsSinceEpoch, label));
          }
        }
        if (isPast) {
          acc.doneSections += secCount;
          acc.doneTimes += meetings;
        }
      }
    }
  }

  final out = byName.values.map((acc) {
    final sortedDates = acc.remainingDateKeys.toList()
      ..sort((a, b) => a.$1.compareTo(b.$1));
    final uniqueLabels = <String>[];
    for (final item in sortedDates) {
      if (!uniqueLabels.contains(item.$2)) uniqueLabels.add(item.$2);
    }
    return CourseStat(
      name: acc.name,
      teachers: acc.teachers.toList(),
      slots: acc.slots.toList(),
      weekCount: acc.weeks.length,
      totalSections: acc.totalSections,
      doneSections: acc.doneSections,
      totalTimes: acc.totalTimes,
      doneTimes: acc.doneTimes,
      remainingDates: uniqueLabels,
      isCustom: acc.isCustom,
    );
  }).toList();

  out.sort((a, b) {
    // Active courses (with remaining dates) first, then by remaining count desc
    final aDone = a.remainingDates.isEmpty ? 1 : 0;
    final bDone = b.remainingDates.isEmpty ? 1 : 0;
    if (aDone != bDone) return aDone.compareTo(bDone);
    return b.totalSections.compareTo(a.totalSections);
  });
  return out;
}

class _StatAcc {
  _StatAcc(this.name);
  final String name;
  final Set<int> weeks = {};
  final Set<String> teachers = {};
  final Set<String> slots = {};
  final Set<(int, String)> remainingDateKeys = {};
  int totalSections = 0;
  int doneSections = 0;
  int totalTimes = 0;
  int doneTimes = 0;
  bool isCustom = false;
}
