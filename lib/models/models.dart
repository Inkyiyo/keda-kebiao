import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

enum CampusKey {
  main('main', '本部校区', 'http://kdfw.hnust.edu.cn/bbxyhd',
      'http://kdfw.hnust.edu.cn/bbxyhd/loginSso?toMenu=xs_kcb'),
  xx('xx', '潇湘学院', 'http://xxfw.hnust.edu.cn/xxxyhd',
      'http://xxfw.hnust.edu.cn/xxxyhd/loginSso?toMenu=xs_kcb');

  const CampusKey(this.key, this.label, this.baseUrl, this.loginSso);
  final String key;
  final String label;
  final String baseUrl;
  final String loginSso;

  static CampusKey fromKey(String? value) =>
      value == 'xx' ? CampusKey.xx : CampusKey.main;
}

const List<String> weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

const List<(String, String)> defaultSections = [
  ('08:00', '08:45'),
  ('08:55', '09:40'),
  ('10:00', '10:45'),
  ('10:55', '11:40'),
  ('14:00', '14:45'),
  ('14:55', '15:40'),
  ('16:00', '16:45'),
  ('16:55', '17:40'),
  ('19:00', '19:45'),
  ('19:55', '20:40'),
  ('20:50', '21:35'),
  ('21:45', '22:30'),
];

class SectionTime {
  const SectionTime({
    required this.index,
    required this.start,
    required this.end,
  });

  final int index;
  final String start;
  final String end;
}

enum CourseSource { official, custom, edited }

class Course {
  const Course({
    required this.id,
    required this.name,
    required this.teacher,
    required this.location,
    required this.start,
    required this.end,
    required this.weeks,
    required this.weekday,
    this.source = CourseSource.official,
    this.colorHue,
    this.note,
  });

  final String id;
  final String name;
  final String teacher;
  final String location;
  final int start;
  final int end;
  final String weeks;
  final int weekday;
  final CourseSource source;
  final double? colorHue;
  final String? note;

  Course copyWith({
    String? id,
    String? name,
    String? teacher,
    String? location,
    int? start,
    int? end,
    String? weeks,
    int? weekday,
    CourseSource? source,
    double? colorHue,
    String? note,
  }) =>
      Course(
        id: id ?? this.id,
        name: name ?? this.name,
        teacher: teacher ?? this.teacher,
        location: location ?? this.location,
        start: start ?? this.start,
        end: end ?? this.end,
        weeks: weeks ?? this.weeks,
        weekday: weekday ?? this.weekday,
        source: source ?? this.source,
        colorHue: colorHue ?? this.colorHue,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'teacher': teacher,
        'location': location,
        'start': start,
        'end': end,
        'weeks': weeks,
        'weekday': weekday,
        'source': source.name,
        'colorHue': colorHue,
        'note': note,
      };

  factory Course.fromJson(Map<String, dynamic> json) => Course(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        teacher: json['teacher'] as String? ?? '',
        location: json['location'] as String? ?? '',
        start: (json['start'] as num?)?.toInt() ?? 1,
        end: (json['end'] as num?)?.toInt() ?? 2,
        weeks: json['weeks'] as String? ?? '',
        weekday: (json['weekday'] as num?)?.toInt() ?? 1,
        source: CourseSource.values.firstWhere(
          (e) => e.name == json['source'],
          orElse: () => CourseSource.official,
        ),
        colorHue: (json['colorHue'] as num?)?.toDouble(),
        note: json['note'] as String?,
      );
}

class DaySchedule {
  const DaySchedule({
    required this.date,
    required this.weekday,
    required this.dayIndex,
    required this.courses,
  });

  final String date;
  final String weekday;
  final int dayIndex;
  final List<Course> courses;

  Map<String, dynamic> toJson() => {
        'date': date,
        'weekday': weekday,
        'dayIndex': dayIndex,
        'courses': courses.map((c) => c.toJson()).toList(),
      };

  factory DaySchedule.fromJson(Map<String, dynamic> json) => DaySchedule(
        date: json['date'] as String? ?? '',
        weekday: json['weekday'] as String? ?? '',
        dayIndex: (json['dayIndex'] as num?)?.toInt() ?? 1,
        courses: (json['courses'] as List<dynamic>? ?? [])
            .map((e) => Course.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class WeekSchedule {
  const WeekSchedule({required this.week, required this.days});

  final int week;
  final List<DaySchedule> days;

  bool get isEmpty => days.every((d) => d.courses.isEmpty);

  Map<String, dynamic> toJson() => {
        'week': week,
        'days': days.map((d) => d.toJson()).toList(),
      };

  factory WeekSchedule.fromJson(Map<String, dynamic> json) => WeekSchedule(
        week: (json['week'] as num?)?.toInt() ?? 1,
        days: (json['days'] as List<dynamic>? ?? [])
            .map((e) => DaySchedule.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

enum OverlayAction { add, edit, hide }

class CourseOverlay {
  const CourseOverlay({
    required this.id,
    required this.termId,
    required this.action,
    this.targetCourseId,
    required this.weekRule,
    required this.weekday,
    this.name,
    this.teacher,
    this.location,
    this.start,
    this.end,
    this.colorHue,
    this.note,
  });

  final String id;
  final String termId;
  final OverlayAction action;
  final String? targetCourseId;
  final String weekRule;
  final int weekday;
  final String? name;
  final String? teacher;
  final String? location;
  final int? start;
  final int? end;
  final double? colorHue;
  final String? note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'termId': termId,
        'action': action.name,
        'targetCourseId': targetCourseId,
        'weekRule': weekRule,
        'weekday': weekday,
        'name': name,
        'teacher': teacher,
        'location': location,
        'start': start,
        'end': end,
        'colorHue': colorHue,
        'note': note,
      };

  factory CourseOverlay.fromJson(Map<String, dynamic> json) => CourseOverlay(
        id: json['id'] as String? ?? '',
        termId: json['termId'] as String? ?? '',
        action: OverlayAction.values.firstWhere(
          (e) => e.name == json['action'],
          orElse: () => OverlayAction.add,
        ),
        targetCourseId: json['targetCourseId'] as String?,
        weekRule: json['weekRule'] as String? ?? '*',
        weekday: (json['weekday'] as num?)?.toInt() ?? 1,
        name: json['name'] as String?,
        teacher: json['teacher'] as String?,
        location: json['location'] as String?,
        start: (json['start'] as num?)?.toInt(),
        end: (json['end'] as num?)?.toInt(),
        colorHue: (json['colorHue'] as num?)?.toDouble(),
        note: json['note'] as String?,
      );
}

class TermProfile {
  const TermProfile({
    required this.id,
    required this.name,
    required this.termStart,
    this.totalWeeks = 20,
    this.kbjcmsid,
  });

  final String id;
  final String name;
  final String termStart;
  final int totalWeeks;
  final String? kbjcmsid;

  TermProfile copyWith({
    String? name,
    String? termStart,
    int? totalWeeks,
    String? kbjcmsid,
  }) =>
      TermProfile(
        id: id,
        name: name ?? this.name,
        termStart: termStart ?? this.termStart,
        totalWeeks: totalWeeks ?? this.totalWeeks,
        kbjcmsid: kbjcmsid ?? this.kbjcmsid,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'termStart': termStart,
        'totalWeeks': totalWeeks,
        'kbjcmsid': kbjcmsid,
      };

  factory TermProfile.fromJson(Map<String, dynamic> json) => TermProfile(
        id: json['id'] as String? ?? 'term_default',
        name: json['name'] as String? ?? '当前学期',
        termStart: json['termStart'] as String? ?? '',
        totalWeeks: (json['totalWeeks'] as num?)?.toInt() ?? 20,
        kbjcmsid: json['kbjcmsid'] as String?,
      );
}

class ReminderSettings {
  const ReminderSettings({
    this.wakeEnabled = false,
    this.wakeLeadMinutes = 55,
    this.remindEnabled = false,
    this.remindLeadMinutes = 30,
    this.remindAllClasses = false,
  });

  final bool wakeEnabled;
  final int wakeLeadMinutes;
  final bool remindEnabled;
  final int remindLeadMinutes;
  final bool remindAllClasses;

  ReminderSettings copyWith({
    bool? wakeEnabled,
    int? wakeLeadMinutes,
    bool? remindEnabled,
    int? remindLeadMinutes,
    bool? remindAllClasses,
  }) =>
      ReminderSettings(
        wakeEnabled: wakeEnabled ?? this.wakeEnabled,
        wakeLeadMinutes: wakeLeadMinutes ?? this.wakeLeadMinutes,
        remindEnabled: remindEnabled ?? this.remindEnabled,
        remindLeadMinutes: remindLeadMinutes ?? this.remindLeadMinutes,
        remindAllClasses: remindAllClasses ?? this.remindAllClasses,
      );

  Map<String, dynamic> toJson() => {
        'wakeEnabled': wakeEnabled,
        'wakeLeadMinutes': wakeLeadMinutes,
        'remindEnabled': remindEnabled,
        'remindLeadMinutes': remindLeadMinutes,
        'remindAllClasses': remindAllClasses,
      };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) =>
      ReminderSettings(
        wakeEnabled: json['wakeEnabled'] as bool? ?? false,
        wakeLeadMinutes: (json['wakeLeadMinutes'] as num?)?.toInt() ?? 55,
        remindEnabled: json['remindEnabled'] as bool? ?? false,
        remindLeadMinutes: (json['remindLeadMinutes'] as num?)?.toInt() ?? 30,
        remindAllClasses: json['remindAllClasses'] as bool? ?? false,
      );
}

class PrismAppearance {
  const PrismAppearance({
    this.themeMode = ThemeMode.system,
    this.colorStyle = ColorStyle.monochrome,
    this.seedColor = const Color(0xFF007AFF),
    this.liquidGlass = true,
  });

  final ThemeMode themeMode;
  final ColorStyle colorStyle;
  final Color seedColor;
  final bool liquidGlass;

  PrismAppearance copyWith({
    ThemeMode? themeMode,
    ColorStyle? colorStyle,
    Color? seedColor,
    bool? liquidGlass,
  }) =>
      PrismAppearance(
        themeMode: themeMode ?? this.themeMode,
        colorStyle: colorStyle ?? this.colorStyle,
        seedColor: seedColor ?? this.seedColor,
        liquidGlass: liquidGlass ?? this.liquidGlass,
      );
}
