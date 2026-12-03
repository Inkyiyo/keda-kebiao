import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/diag.dart';
import '../core/hnust_client.dart';
import '../core/parser.dart';
import '../core/schedule_engine.dart';
import '../models/models.dart';

const Color kAzureSeed = Color(0xFF007AFF);

class AppState {
  const AppState({
    this.initialized = false,
    this.loggedIn = false,
    this.demo = false,
    this.loading = false,
    this.scanning = false,
    this.scannedWeeks = 0,
    this.username = '',
    this.campus = CampusKey.main,
    this.token = '',
    this.cookies = const {},
    this.activeTermId = 'term_default',
    this.terms = const [],
    this.overlays = const [],
    this.reminders = const ReminderSettings(),
    this.appearance = const PrismAppearance(
      seedColor: kAzureSeed,
      liquidGlass: true,
    ),
    this.selectedWeek = 1,
    this.currentSchedule,
    this.error,
  });

  final bool initialized;
  final bool loggedIn;
  final bool demo;
  final bool loading;
  final bool scanning;
  final int scannedWeeks;
  final String username;
  final CampusKey campus;
  final String token;
  final Map<String, String> cookies;
  final String activeTermId;
  final List<TermProfile> terms;
  final List<CourseOverlay> overlays;
  final ReminderSettings reminders;
  final PrismAppearance appearance;
  final int selectedWeek;
  final WeekSchedule? currentSchedule;
  final String? error;

  TermProfile get activeTerm =>
      terms.where((t) => t.id == activeTermId).firstOrNull ??
      (terms.isNotEmpty
          ? terms.first
          : TermProfile(
              id: 'term_default',
              name: '2026-2027 第一学期',
              termStart: getDemoTermStart(),
            ));

  int get currentWeek =>
      computeTodayWeek(activeTerm.termStart, activeTerm.totalWeeks);

  AppState copyWith({
    bool? initialized,
    bool? loggedIn,
    bool? demo,
    bool? loading,
    bool? scanning,
    int? scannedWeeks,
    String? username,
    CampusKey? campus,
    String? token,
    Map<String, String>? cookies,
    String? activeTermId,
    List<TermProfile>? terms,
    List<CourseOverlay>? overlays,
    ReminderSettings? reminders,
    PrismAppearance? appearance,
    int? selectedWeek,
    WeekSchedule? currentSchedule,
    String? error,
    bool clearError = false,
  }) =>
      AppState(
        initialized: initialized ?? this.initialized,
        loggedIn: loggedIn ?? this.loggedIn,
        demo: demo ?? this.demo,
        loading: loading ?? this.loading,
        scanning: scanning ?? this.scanning,
        scannedWeeks: scannedWeeks ?? this.scannedWeeks,
        username: username ?? this.username,
        campus: campus ?? this.campus,
        token: token ?? this.token,
        cookies: cookies ?? this.cookies,
        activeTermId: activeTermId ?? this.activeTermId,
        terms: terms ?? this.terms,
        overlays: overlays ?? this.overlays,
        reminders: reminders ?? this.reminders,
        appearance: appearance ?? this.appearance,
        selectedWeek: selectedWeek ?? this.selectedWeek,
        currentSchedule: currentSchedule ?? this.currentSchedule,
        error: clearError ? null : (error ?? this.error),
      );
}

class AppNotifier extends StateNotifier<AppState> {
  AppNotifier() : super(const AppState()) {
    _bootstrap();
  }

  final DiagLogger diag = DiagLogger();
  final Map<String, WeekSchedule> _weekCache = {};
  SharedPreferences? _prefs;
  bool _prefetching = false;

  static const _kStateKey = 'kebiao_flutter_state_v2';
  static const _kWidgetSnapshotKey = 'widget_snapshot';
  static const _widgetChannel = MethodChannel('cn.kebiao/widgets');

  Future<void> _bootstrap() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
    final raw = _prefs?.getString(_kStateKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('Invalid state root');
        }
        final json = decoded;
        final terms = <TermProfile>[];
        for (final e in (json['terms'] as List<dynamic>? ?? [])) {
          try {
            if (e is Map<String, dynamic>) terms.add(TermProfile.fromJson(e));
          } catch (_) {}
        }
        final overlays = <CourseOverlay>[];
        for (final e in (json['overlays'] as List<dynamic>? ?? [])) {
          try {
            if (e is Map<String, dynamic>) overlays.add(CourseOverlay.fromJson(e));
          } catch (_) {}
        }
        final demo = json['demo'] as bool? ?? false;
        final token = json['token'] as String? ?? '';
        final themeMode = ThemeMode.values.firstWhere(
          (e) => e.name == json['themeMode'],
          orElse: () => ThemeMode.system,
        );
        final colorStyle = ColorStyle.values.firstWhere(
          (e) => e.name == json['colorStyle'],
          orElse: () => ColorStyle.vivid,
        );

        final cachedWeeks = json['weekCache'];
        if (cachedWeeks is Map) {
          for (final entry in cachedWeeks.entries) {
            try {
              if (entry.value is Map) {
                _weekCache['${entry.key}'] = WeekSchedule.fromJson(
                  Map<String, dynamic>.from(entry.value as Map),
                );
              }
            } catch (_) {}
          }
        }

        final defaultTerm = TermProfile(
          id: 'term_default',
          name: '2026-2027 第一学期',
          termStart: getDemoTermStart(),
        );
        final effectiveTerms = terms.isNotEmpty ? terms : [defaultTerm];
        final activeId = json['activeTermId'] as String? ?? effectiveTerms.first.id;
        final activeTerm = effectiveTerms
                .where((t) => t.id == activeId)
                .firstOrNull ??
            effectiveTerms.first;
        final curWeek = computeTodayWeek(activeTerm.termStart, activeTerm.totalWeeks);
        final cachedRaw = demo
            ? buildDemoWeek(curWeek, activeTerm.termStart)
            : _weekCache['${activeTerm.id}:w$curWeek'];
        final initialSchedule = cachedRaw != null
            ? applyOverlays(cachedRaw, overlays, activeTerm.id)
            : WeekSchedule(
                week: curWeek,
                days: [
                  for (var i = 0; i < 7; i++)
                    DaySchedule(
                      date: '',
                      weekday: weekdayLabels[i],
                      dayIndex: i + 1,
                      courses: const [],
                    ),
                ],
              );

        ReminderSettings reminders = const ReminderSettings();
        try {
          if (json['reminders'] is Map<String, dynamic>) {
            reminders = ReminderSettings.fromJson(json['reminders'] as Map<String, dynamic>);
          }
        } catch (_) {}

        final cookies = <String, String>{};
        if (json['cookies'] is Map) {
          for (final entry in (json['cookies'] as Map).entries) {
            cookies['${entry.key}'] = '${entry.value}';
          }
        }

        state = state.copyWith(
          initialized: true,
          loggedIn: demo || token.isNotEmpty,
          demo: demo,
          username: json['username'] as String? ?? '',
          campus: CampusKey.fromKey(json['campus'] as String?),
          token: token,
          cookies: cookies,
          activeTermId: activeTerm.id,
          terms: effectiveTerms,
          overlays: overlays,
          reminders: reminders,
          appearance: PrismAppearance(
            themeMode: themeMode,
            colorStyle: colorStyle,
            seedColor: kAzureSeed,
            liquidGlass: true,
          ),
          selectedWeek: curWeek,
          currentSchedule: initialSchedule,
          scannedWeeks: _countCachedWeeks(activeTerm.id),
        );
        if (state.loggedIn && !demo) {
          loadWeek(null);
          prefetchAllWeeks();
        }
        return;
      } catch (_) {
        await _prefs?.remove(_kStateKey);
      }
    }

    final defaultTerm = TermProfile(
      id: 'term_default',
      name: '2026-2027 第一学期',
      termStart: getDemoTermStart(),
    );
    state = state.copyWith(
      initialized: true,
      terms: [defaultTerm],
      activeTermId: defaultTerm.id,
      selectedWeek: 12,
    );
  }

  int _countCachedWeeks(String termId) =>
      _weekCache.keys.where((k) => k.startsWith('$termId:w')).length;

  Future<void> _persist() async {
    await _prefs?.setString(
      _kStateKey,
      jsonEncode({
        'demo': state.demo,
        'username': state.username,
        'campus': state.campus.key,
        'token': state.token,
        'cookies': state.cookies,
        'activeTermId': state.activeTermId,
        'terms': state.terms.map((t) => t.toJson()).toList(),
        'overlays': state.overlays.map((o) => o.toJson()).toList(),
        'reminders': state.reminders.toJson(),
        'themeMode': state.appearance.themeMode.name,
        'colorStyle': state.appearance.colorStyle.name,
        'weekCache': _weekCache.map((k, v) => MapEntry(k, v.toJson())),
      }),
    );
    await _syncAndroidWidgets();
  }

  /// Write compact JSON snapshot for Android Home Screen Widgets & trigger native refresh.
  Future<void> _syncAndroidWidgets() async {
    if (_prefs == null) return;
    final term = state.activeTerm;
    final sections = buildSections();
    final daysMap = <String, List<Map<String, dynamic>>>{};

    for (var w = 1; w <= term.totalWeeks; w++) {
      final raw = state.demo
          ? buildDemoWeek(w, term.termStart)
          : _weekCache['${term.id}:w$w'];
      if (raw == null) continue;
      final merged = applyOverlays(raw, state.overlays, term.id);
      for (final d in merged.days) {
        if (d.date.isEmpty) continue;
        daysMap[d.date] = [
          for (final c in d.courses)
            {
              'name': c.name,
              'location': c.location,
              'teacher': c.teacher,
              'start': sections[(c.start - 1).clamp(0, sections.length - 1)].start,
              'end': sections[(c.end - 1).clamp(0, sections.length - 1)].end,
            }
        ];
      }
    }

    await _prefs!.setString(
      _kWidgetSnapshotKey,
      jsonEncode({
        'loggedIn': state.loggedIn,
        'week': state.currentWeek,
        'days': daysMap,
      }),
    );
    try {
      await _widgetChannel.invokeMethod<void>('refresh');
    } catch (_) {
      // Non-Android platforms ignore MethodChannel
    }
  }

  Future<void> enterDemo() async {
    final term = state.activeTerm.copyWith(termStart: getDemoTermStart(), totalWeeks: 20);
    final nextTerms = [
      for (final t in state.terms) t.id == term.id ? term : t,
    ];
    final demoSched = applyOverlays(
      buildDemoWeek(12, term.termStart),
      state.overlays,
      term.id,
    );
    state = state.copyWith(
      loggedIn: true,
      demo: true,
      username: '演示账号',
      terms: nextTerms.isEmpty ? [term] : nextTerms,
      selectedWeek: 12,
      currentSchedule: demoSched,
      scannedWeeks: 20,
      clearError: true,
    );
    await _persist();
  }

  Future<String?> login({
    required String username,
    required String password,
    required CampusKey campus,
  }) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final client = HnustClient(campus: campus, diag: diag);
      final token = await client.login(username, password);
      state = state.copyWith(
        loading: false,
        loggedIn: true,
        demo: false,
        username: username.trim(),
        campus: campus,
        token: token,
        cookies: client.cookies,
      );
      _weekCache.clear();
      await _persist();
      await loadWeek(null, force: true);
      // Immediately prefetch all 1..totalWeeks concurrently in background!
      prefetchAllWeeks(force: true);
      return null;
    } on HnustError catch (e) {
      state = state.copyWith(loading: false, error: e.message);
      return e.message;
    } catch (e) {
      final msg = '连接失败：$e';
      state = state.copyWith(loading: false, error: msg);
      return msg;
    }
  }

  Future<void> logout() async {
    _weekCache.clear();
    state = state.copyWith(
      loggedIn: false,
      demo: false,
      token: '',
      cookies: const {},
      username: '',
      scannedWeeks: 0,
      clearError: true,
    );
    await _persist();
  }

  Future<void> loadWeek(int? week, {bool force = false}) async {
    var term = state.activeTerm;
    final requested = week?.clamp(1, term.totalWeeks);
    state = state.copyWith(
      selectedWeek: requested ?? state.selectedWeek,
      loading: true,
      clearError: true,
    );

    try {
      WeekSchedule raw;
      if (state.demo) {
        final w = requested ?? computeTodayWeek(term.termStart, term.totalWeeks);
        raw = buildDemoWeek(w, term.termStart);
      } else {
        final cacheKey = requested != null ? '${term.id}:w$requested' : null;
        if (!force && cacheKey != null && _weekCache.containsKey(cacheKey)) {
          raw = _weekCache[cacheKey]!;
        } else {
          final client = HnustClient(
            campus: state.campus,
            diag: diag,
            token: state.token,
            cookies: state.cookies,
          );
          final kbjcmsid = await client.getKbjcmsid(cached: term.kbjcmsid);
          raw = await client.fetchWeek(week: requested, kbjcmsid: kbjcmsid);
          String? inferredStart;
          if (raw.days.isNotEmpty) {
            final mon = parseIsoDate(raw.days.first.date);
            if (mon != null && raw.week >= 1) {
              inferredStart = formatIsoDate(mon.subtract(Duration(days: (raw.week - 1) * 7)));
            }
          }
          if (term.kbjcmsid != kbjcmsid ||
              (inferredStart != null && inferredStart != term.termStart)) {
            term = term.copyWith(kbjcmsid: kbjcmsid, termStart: inferredStart ?? term.termStart);
            state = state.copyWith(
              terms: [for (final t in state.terms) t.id == term.id ? term : t],
              cookies: client.cookies,
            );
          }
          _weekCache['${term.id}:w${raw.week}'] = raw;
          await _persist();
        }
      }
      final merged = applyOverlays(raw, state.overlays, term.id);
      state = state.copyWith(
        loading: false,
        selectedWeek: merged.week,
        currentSchedule: merged,
        scannedWeeks: state.demo ? term.totalWeeks : _countCachedWeeks(term.id),
      );
    } on HnustError catch (e) {
      state = state.copyWith(loading: false, error: e.message);
    } catch (e) {
      state = state.copyWith(loading: false, error: '加载课表失败：$e');
    }
  }

  /// Concurrently fetch all weeks 1..totalWeeks in parallel batches of 5.
  Future<void> prefetchAllWeeks({bool force = false}) async {
    if (!state.loggedIn || state.demo || _prefetching) return;
    _prefetching = true;
    final term = state.activeTerm;
    final total = term.totalWeeks;
    state = state.copyWith(scanning: true);

    try {
      final client = HnustClient(
        campus: state.campus,
        diag: diag,
        token: state.token,
        cookies: state.cookies,
      );
      final kbjcmsid = await client.getKbjcmsid(cached: term.kbjcmsid);

      final pending = <int>[
        for (var w = 1; w <= total; w++)
          if (force || !_weekCache.containsKey('${term.id}:w$w')) w,
      ];

      const concurrency = 5;
      for (var i = 0; i < pending.length; i += concurrency) {
        final batch = pending.sublist(
          i,
          (i + concurrency) > pending.length ? pending.length : (i + concurrency),
        );
        await Future.wait(
          batch.map((w) async {
            try {
              final sched = await client.fetchWeek(week: w, kbjcmsid: kbjcmsid);
              _weekCache['${term.id}:w$w'] = sched;
            } catch (_) {
              // Keep going for other weeks
            }
          }),
        );
        if (!mounted) return;
        state = state.copyWith(scannedWeeks: _countCachedWeeks(term.id));
      }

      diag.record('S', '并发拉取完成：已缓存 ${_countCachedWeeks(term.id)}/$total 周');
      await _persist();
      // Refresh currently displayed week with fresh cache
      final curRaw = _weekCache['${term.id}:w${state.selectedWeek}'];
      if (curRaw != null && mounted) {
        state = state.copyWith(
          currentSchedule: applyOverlays(curRaw, state.overlays, term.id),
        );
      }
    } catch (_) {
    } finally {
      _prefetching = false;
      if (mounted) {
        state = state.copyWith(
          scanning: false,
          scannedWeeks: _countCachedWeeks(term.id),
        );
      }
    }
  }

  Future<void> saveOverlay(CourseOverlay overlay) async {
    final list = [...state.overlays];
    final idx = list.indexWhere((o) => o.id == overlay.id);
    if (idx >= 0) {
      list[idx] = overlay;
    } else {
      list.add(overlay);
    }
    state = state.copyWith(overlays: list);
    await _persist();
    await loadWeek(state.selectedWeek);
  }

  Future<void> deleteOverlay(String id) async {
    state = state.copyWith(
      overlays: state.overlays.where((o) => o.id != id).toList(),
    );
    await _persist();
    await loadWeek(state.selectedWeek);
  }

  Future<void> addTerm(String name, String termStart, int totalWeeks) async {
    final created = TermProfile(
      id: 'term_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      termStart: termStart,
      totalWeeks: totalWeeks,
    );
    state = state.copyWith(
      terms: [...state.terms, created],
      activeTermId: created.id,
    );
    await _persist();
    await loadWeek(state.currentWeek);
  }

  Future<void> switchTerm(String id) async {
    if (!state.terms.any((t) => t.id == id)) return;
    state = state.copyWith(activeTermId: id);
    await _persist();
    await loadWeek(state.currentWeek);
  }

  Future<void> deleteTerm(String id) async {
    if (state.terms.length <= 1) return;
    final nextTerms = state.terms.where((t) => t.id != id).toList();
    state = state.copyWith(
      terms: nextTerms,
      activeTermId: state.activeTermId == id ? nextTerms.first.id : state.activeTermId,
      overlays: state.overlays.where((o) => o.termId != id).toList(),
    );
    await _persist();
    await loadWeek(state.currentWeek);
  }

  Future<void> updateReminders(ReminderSettings next) async {
    state = state.copyWith(reminders: next);
    await _persist();
  }

  Future<void> updateAppearance(PrismAppearance next) async {
    // Always enforce Azure seed color and Liquid Glass ON
    state = state.copyWith(
      appearance: next.copyWith(seedColor: kAzureSeed, liquidGlass: true),
    );
    await _persist();
  }

  /// Compute full-term course statistics (total/done/remaining sections & remaining dates).
  List<CourseStat> computeCourseStats() {
    final term = state.activeTerm;
    final weeks = <WeekSchedule>[];
    for (var w = 1; w <= term.totalWeeks; w++) {
      final raw = state.demo
          ? buildDemoWeek(w, term.termStart)
          : _weekCache['${term.id}:w$w'];
      if (raw == null) continue;
      weeks.add(applyOverlays(raw, state.overlays, term.id));
    }
    return aggregateCourseStats(weeks, buildSections());
  }
}

final appProvider = StateNotifierProvider<AppNotifier, AppState>(
  (ref) => AppNotifier(),
);
