import '../models/models.dart';
import 'diag.dart';

class HnustError implements Exception {
  HnustError(this.message, {this.kind = 'error', this.needCaptcha = false});

  final String message;
  final String kind;
  final bool needCaptcha;

  @override
  String toString() => message;
}

String cleanText(Object? v) =>
    (v ?? '').toString().replaceAll(RegExp(r'\s+'), ' ').trim();

String shortenLocation(String raw) =>
    raw.replaceAllMapped(RegExp(r'第([一二三四五六七八九十]+)教学楼'), (m) => '${m[1]}教');

String makeCourseId(int weekday, int start, String name, String location) =>
    'off_${weekday}_${start}_${name}_$location';

String? findExecution(String html) {
  final m1 = RegExp(r'name="execution"\s+value="([^"]+)"').firstMatch(html);
  if (m1 != null) return m1.group(1);
  final m2 = RegExp(r'value="([^"]+)"\s+name="execution"').firstMatch(html);
  return m2?.group(1);
}

String? extractLoginAlert(String html) {
  final bm = RegExp(r'id="loginError1"([\s\S]*?)</el-alert>').firstMatch(html);
  final block = bm?.group(1) ?? html;
  final am = RegExp(r'<el-alert[^>]*title="([^"]+)"').firstMatch(block);
  return am?.group(1)?.trim().replaceAll(RegExp(r'。+$'), '');
}

bool isCaptchaNeeded(String html, String? message) {
  if (message != null && message.contains('验证码')) return true;
  if (!html.contains('id="loginError1"')) return false;
  final tail = html.split('id="loginError1"').last;
  final slice = tail.length > 2000 ? tail.substring(0, 2000) : tail;
  return slice.contains('captcha') && slice.contains('captcha.jpg');
}

String? extractTokenFromUrl(String rawUrl) {
  if (rawUrl.isEmpty) return null;
  final uri = Uri.tryParse(rawUrl);
  if (uri == null) return null;
  for (final k in ['token', 'Token']) {
    final v = uri.queryParameters[k]?.trim();
    if (v != null && v.length > 16) return v;
  }
  if (uri.fragment.isNotEmpty) {
    final qIdx = uri.fragment.indexOf('?');
    final fragQuery = qIdx >= 0 ? uri.fragment.substring(qIdx + 1) : uri.fragment;
    final params = Uri.splitQueryString(fragQuery);
    for (final k in ['token', 'Token']) {
      final v = params[k]?.trim();
      if (v != null && v.length > 16) return v;
    }
  }
  return null;
}

final List<RegExp> _tokenInText = [
  RegExp(r'''[?&]token=([^&\s"'<>]{16,})''', caseSensitive: false),
  RegExp(r'''["']token["']\s*[=:]\s*["']([^"']{16,})["']''', caseSensitive: false),
  RegExp(r'\btoken\s*[=:]\s*([A-Za-z0-9\-_.%+/=]{16,})', caseSensitive: false),
];

String? extractTokenFromText(String? text) {
  if (text == null || text.isEmpty) return null;
  for (final re in _tokenInText) {
    final m = re.firstMatch(text);
    if (m != null) {
      final raw = m.group(1)!;
      final decoded = _tryDecode(raw).trim();
      if (decoded.length > 16) return decoded;
    }
  }
  return null;
}

String _tryDecode(String s) {
  try {
    return Uri.decodeComponent(s);
  } catch (_) {
    return s;
  }
}

bool looksLikeCasLogin(String? html) =>
    html != null && html.contains('name="execution"');

final List<RegExp> _softRedirects = [
  RegExp(r'''location\s*\.\s*(?:href\s*=|replace\s*\(\s*)\s*["']([^"']+)["']''', caseSensitive: false),
  RegExp(r'''window\s*\.\s*location\s*=\s*["']([^"']+)["']''', caseSensitive: false),
  RegExp(r'''http-equiv=["']refresh["'][^>]*?url=([^"';]+)''', caseSensitive: false),
];

String? extractSoftRedirect(String? html) {
  if (html == null || html.isEmpty || html.length > 200000) return null;
  for (final re in _softRedirects) {
    final m = re.firstMatch(html);
    if (m != null) {
      final target = m.group(1)!.trim();
      if (target.isNotEmpty &&
          !target.toLowerCase().startsWith('javascript:') &&
          !target.startsWith('#')) {
        return target;
      }
    }
  }
  return null;
}

/// Parses compact HNUST `classTime` ("30304", "0304", "03040506", "第3-4节", "0909").
(int, int)? parseSectionsFromClassTime(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  if (text.isEmpty) return null;

  if (RegExp(r'^\d+$').hasMatch(text)) {
    var d = text;
    if (d.length.isOdd && d.length >= 5) {
      d = d.substring(1);
    }
    if (d.length == 3) {
      final a = int.parse(d[0]);
      final b = int.parse(d.substring(1));
      return (a >= 1 && a <= b && b <= 30) ? (a, b) : null;
    }
    if (d.length.isEven && d.length >= 4) {
      final a = int.parse(d.substring(0, 2));
      final b = int.parse(d.substring(d.length - 2));
      return (a >= 1 && a <= b && b <= 30) ? (a, b) : null;
    }
    if (d.length <= 2) {
      final a = int.parse(d);
      return (a >= 1 && a <= 30) ? (a, a) : null;
    }
    return null;
  }

  final cleaned = text.replaceAll(RegExp(r'[^0-9\-~]'), '');
  final parts = (cleaned.contains('-') ? cleaned.split('-') : cleaned.split('~'))
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.length >= 2) {
    final a = int.tryParse(parts[0]) ?? 0;
    final b = int.tryParse(parts[1]) ?? 0;
    if (a >= 1 && a <= 14 && b >= a) return (a, b);
  } else if (parts.length == 1) {
    final a = int.tryParse(parts[0]) ?? 0;
    if (a >= 1 && a <= 14) return (a, a + 1);
  }
  return null;
}

Object? _first(Map<dynamic, dynamic> raw, List<String> keys) {
  for (final k in keys) {
    final v = raw[k];
    if (v != null && v.toString().isNotEmpty) return v;
  }
  return null;
}

int _intField(Map<dynamic, dynamic> raw, List<String> keys) {
  for (final k in keys) {
    if (raw.containsKey(k)) {
      final digits = raw[k].toString().replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isNotEmpty) return int.tryParse(digits) ?? 0;
    }
  }
  return 0;
}

int weekdayNumber(Object? xqmc) {
  if (xqmc == null) return -1;
  final s = xqmc.toString().trim();
  const map = {
    '一': 1,
    '二': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
  };
  for (final entry in map.entries) {
    if (s.contains(entry.key)) return entry.value;
  }
  if (s.contains('日') || s.contains('天')) return 7;
  final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isNotEmpty) {
    final v = int.tryParse(digits) ?? -1;
    if (v >= 1 && v <= 7) return v;
  }
  return -1;
}

int _courseWeekday(Map<dynamic, dynamic> raw) {
  final ct = _first(raw, ['classTime', 'courseTime']);
  if (ct != null) {
    final d = ct.toString().replaceAll(RegExp(r'\D'), '');
    if (d.length >= 5) {
      final v = int.tryParse(d[0]) ?? -1;
      if (v >= 1 && v <= 7) return v;
    }
  }
  final wd = _first(raw, ['xqj', 'weekDay', 'day', 'weekday', 'dayOfWeek', 'xqmc']);
  if (wd != null) {
    final v = weekdayNumber(wd);
    if (v > 0) return v;
    final digits = wd.toString().replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isNotEmpty) {
      final n = int.tryParse(digits) ?? -1;
      if (n == 0) return 7;
      if (n >= 1 && n <= 7) return n;
    }
  }
  return -1;
}

List<dynamic> _extractDayCourses(List<dynamic> items, int index) {
  if (index >= items.length) return const [];
  final el = items[index];
  if (el is List) return el;
  if (el is Map) {
    for (final k in ['courses', 'list', 'courseList']) {
      final nested = el[k];
      if (nested is List) return nested;
    }
    if (_first(el, ['courseName', 'kcmc', 'name', 'course_name']) != null) {
      return [el];
    }
  }
  return const [];
}

Course? _toCourse(Map<dynamic, dynamic> raw, int weekday) {
  final nameRaw = _first(raw, ['courseName', 'kcmc', 'name', 'course_name', 'KCMC', 'course']);
  if (nameRaw == null) return null;

  (int, int)? rng;
  final timeText = _first(raw, ['classTime', 'courseTime', 'jcs', 'jc', 'kcsj', 'section', 'sksj', 'jieshu']);
  if (timeText != null) rng = parseSectionsFromClassTime(timeText);
  if (rng == null) {
    final s = _intField(raw, ['ksjc', 'kssj', 'startSection', 'start', 'startPeriod', 'ksj']);
    final e = _intField(raw, ['jsjc', 'jssj', 'endSection', 'end', 'endPeriod', 'jsj']);
    if (s > 0) rng = (s, e > 0 ? e : s + 1);
  }
  rng ??= (1, 2);

  final name = cleanText(nameRaw);
  final teacher = cleanText(_first(raw, ['teacherName', 'jsxm', 'teacher', 'js', 'JSXM']));
  final locRaw = _first(raw, ['location', 'jsmc', 'classroom', 'classRoom', 'room', 'place', 'JSMC']);
  final location = locRaw != null ? cleanText(shortenLocation(locRaw.toString())) : '';
  final weeks = cleanText(_first(raw, ['classWeek', 'zc', 'weeks', 'skzc', 'weekOfSemester']));

  // The course's own classTime is authoritative for its weekday (v1 does
  // the same). The day blocks the API returns start on Sunday, not Monday,
  // so a block index must never be treated as the weekday.
  final ownWd = _courseWeekday(raw);
  final wd = ownWd > 0 ? ownWd : weekday;

  return Course(
    id: makeCourseId(wd, rng.$1, name, location),
    name: name,
    teacher: teacher,
    location: location,
    start: rng.$1,
    end: rng.$2,
    weeks: weeks,
    weekday: wd,
  );
}

List<Course> mergeAdjacentCourses(List<Course> courses) {
  final merged = <Course>[];
  for (final c in courses) {
    if (merged.isNotEmpty) {
      final last = merged.last;
      if (last.name == c.name &&
          last.location == c.location &&
          c.start <= last.end + 1 &&
          !(last.end == 4 && c.start == 5)) {
        final nextTeacher = (c.teacher.isNotEmpty && !last.teacher.contains(c.teacher))
            ? [last.teacher, c.teacher].where((e) => e.isNotEmpty).join(' / ')
            : last.teacher;
        merged[merged.length - 1] = last.copyWith(
          end: c.end > last.end ? c.end : last.end,
          teacher: nextTeacher,
        );
        continue;
      }
    }
    merged.add(c);
  }
  return merged;
}

WeekSchedule normalizeCurriculum(
  Map<String, dynamic> payload, {
  int? wantedWeek,
  DiagLogger? diag,
}) {
  var data = payload['data'];
  if (data is Map<String, dynamic>) data = [data];
  if (data is! List || data.isEmpty) {
    throw HnustError('教务系统没有返回课表数据', kind: 'server');
  }

  final block = (data.first is Map ? data.first as Map : const {});
  var week = wantedWeek;
  if (week == null || week <= 0) {
    final rawWeek = '${block['week'] ?? ''}'.replaceAll('.0', '').trim();
    week = int.tryParse(rawWeek) ?? double.tryParse(rawWeek)?.toInt() ?? 1;
  }

  final dates = (block['date'] is List ? block['date'] as List : const []);
  var items = <dynamic>[];
  final rawItem = block['item'];
  if (rawItem is List) {
    items = rawItem;
  } else if (rawItem is Map) {
    final keys = rawItem.keys.where((k) => RegExp(r'^\d+$').hasMatch('$k')).toList()
      ..sort((a, b) => int.parse('$a').compareTo(int.parse('$b')));
    items = keys.map((k) => rawItem[k]).toList();
  }

  final dayTotal = dates.length > 7 ? dates.length : 7;
  final perDay = List.generate(dayTotal, (_) => <Course>[]);
  var parsedTotal = 0;

  // Primary: per-day `item` array/map (matches HnustClient.java dayCourses).
  // NOTE: the API's day blocks start on Sunday, so the block index is NOT
  // the weekday. The day's true weekday comes from its xqmc entry.
  for (var i = 0; i < dayTotal; i++) {
    final dateInfo0 = (i < dates.length && dates[i] is Map) ? dates[i] as Map : const {};
    final dayWd = weekdayNumber(dateInfo0['xqmc']);
    final fallbackWd = dayWd > 0 ? dayWd : i + 1;
    final rawCourses = _extractDayCourses(items, i);
    for (final raw in rawCourses) {
      if (raw is! Map) continue;
      final c = _toCourse(raw, fallbackWd);
      if (c != null) {
        perDay[i].add(c);
        parsedTotal++;
      }
    }
  }

  // Fallback: flat `courses` array carrying weekday fields (matches HnustClient.java L1059)
  if (parsedTotal == 0 && block['courses'] is List && (block['courses'] as List).isNotEmpty) {
    final byWeekday = <int, int>{};
    for (var i = 0; i < dayTotal; i++) {
      final info = (i < dates.length && dates[i] is Map) ? dates[i] as Map : const {};
      final wd = weekdayNumber(info['xqmc']);
      if (wd > 0) byWeekday[wd] = i;
    }
    for (final raw in (block['courses'] as List)) {
      if (raw is! Map) continue;
      final wd = _courseWeekday(raw);
      final idx = byWeekday[wd] ?? (wd >= 1 && wd <= dayTotal ? wd - 1 : 0);
      final c = _toCourse(raw, idx + 1);
      if (c != null) {
        perDay[idx].add(c);
        parsedTotal++;
      }
    }
  }

  diag?.record('I', '解析第 $week 周课表：keys=${block.keys.toList()}，共解析 $parsedTotal 门课');

  final days = <DaySchedule>[];
  for (var i = 0; i < dayTotal; i++) {
    final expanded = <Course>[];
    for (final c in perDay[i]) {
      if (c.start <= 4 && c.end >= 5) {
        expanded.add(c.copyWith(end: 4, id: '${c.id}_am'));
        expanded.add(c.copyWith(start: 5, id: '${c.id}_pm'));
      } else {
        expanded.add(c);
      }
    }
    expanded.sort((a, b) => a.start != b.start ? a.start.compareTo(b.start) : a.name.compareTo(b.name));
    final dateInfo = (i < dates.length && dates[i] is Map) ? dates[i] as Map : const {};
    final effWd = weekdayNumber(dateInfo['xqmc']);
    final dayIndex = effWd > 0 ? effWd : i + 1;
    days.add(DaySchedule(
      date: cleanText(dateInfo['mxrq']),
      weekday: cleanText(dateInfo['xqmc']).isNotEmpty
          ? cleanText(dateInfo['xqmc'])
          : (dayIndex >= 1 && dayIndex <= 7 ? weekdayLabels[dayIndex - 1] : ''),
      dayIndex: dayIndex,
      courses: mergeAdjacentCourses(expanded),
    ));
  }
  return WeekSchedule(week: week, days: days);
}
