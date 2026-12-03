import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/diag.dart';
import '../core/hnust_client.dart';
import '../core/parser.dart';
import '../core/schedule_engine.dart';
import '../models/models.dart';

class AppState {
  const AppState({
    this.initialized = false,
    this.loggedIn = false,
    this.demo = false,
    this.loading = false,
    this.username = '',
    this.campus = CampusKey.main,
    this.token = '',
    this.activeTermId = 'term_default',
    this.terms = const [],
    this.overlays = const [],
    this.reminders = const ReminderSettings(),
    this.appearance = const PrismAppearance(),
    this.selectedWeek = 1,
    this.currentSchedule,
    this.error,
  });

  final bool initialized;
  final bool loggedIn;
  final bool demo;
  final bool loading;
  final String username;
  final CampusKey campus;
  final String token;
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
    String? username,
    CampusKey? campus,
    String? token,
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
        username: username ?? this.username,
        campus: campus ?? this.campus,
        token: token ?? this.token,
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

  static const _kStateKey = 'kebiao_flutter_state_v2';

  Future<void> _bootstrap() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs?.getString(_kStateKey);
    if (raw != null) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        final terms = (json['terms'] as List<dynamic>? ?? [])
            .map((e) => TermProfile.fromJson(e as Map<String, dynamic>))
            .toList();
        final overlays = (json['overlays'] as List<dynamic>? ?? [])
            .map((e) => CourseOverlay.fromJson(e as Map<String, dynamic>))
            .toList();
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
        final seedVal = (json['seedColor'] as num?)?.toInt() ?? 0xFF007AFF;
        final glass = json['liquidGlass'] as bool? ?? true;

        final defaultTerm = TermProfile(
          id: 'term_default',
          name: '2026-2027 第一学期',
          termStart: getDemoTermStart(),
        );
        final effectiveTerms = terms.isNotEmpty ? terms : [defaultTerm];
        final activeId = json['activeTermId'] as String? ?? effectiveTerms.first.id;

        state = state.copyWith(
          initialized: true,
          loggedIn: demo || token.isNotEmpty,
          demo: demo,
          username: json['username'] as String? ?? '',
          campus: CampusKey.fromKey(json['campus'] as String?),
          token: token,
          activeTermId: activeId,
          terms: effectiveTerms,
          overlays: overlays,
          reminders: json['reminders'] != null
              ? ReminderSettings.fromJson(json['reminders'] as Map<String, dynamic>)
              : const ReminderSettings(),
          appearance: PrismAppearance(
            themeMode: themeMode,
            colorStyle: colorStyle,
            seedColor: Color(seedVal),
            liquidGlass: glass,
          ),
        );
        if (state.loggedIn) {
          await loadWeek(state.currentWeek);
        }
        return;
      } catch (_) {}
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

  Future<void> _persist() async {
    await _prefs?.setString(
      _kStateKey,
      jsonEncode({
        'demo': state.demo,
        'username': state.username,
        'campus': state.campus.key,
        'token': state.token,
        'activeTermId': state.activeTermId,
        'terms': state.terms.map((t) => t.toJson()).toList(),
        'overlays': state.overlays.map((o) => o.toJson()).toList(),
        'reminders': state.reminders.toJson(),
        'themeMode': state.appearance.themeMode.name,
        'colorStyle': state.appearance.colorStyle.name,
        'seedColor': state.appearance.seedColor.toARGB32(),
        'liquidGlass': state.appearance.liquidGlass,
      }),
    );
  }

  Future<void> enterDemo() async {
    final term = state.activeTerm.copyWith(termStart: getDemoTermStart(), totalWeeks: 20);
    final nextTerms = [
      for (final t in state.terms) t.id == term.id ? term : t,
    ];
    state = state.copyWith(
      loggedIn: true,
      demo: true,
      username: '演示账号',
      terms: nextTerms.isEmpty ? [term] : nextTerms,
      clearError: true,
    );
    await _persist();
    await loadWeek(12);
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
      );
      _weekCache.clear();
      await _persist();
      await loadWeek(state.currentWeek, force: true);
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
      username: '',
      clearError: true,
    );
    await _persist();
  }

  Future<void> loadWeek(int week, {bool force = false}) async {
    final term = state.activeTerm;
    final clamped = week.clamp(1, term.totalWeeks);
    state = state.copyWith(selectedWeek: clamped, loading: true, clearError: true);

    try {
      WeekSchedule raw;
      if (state.demo) {
        raw = buildDemoWeek(clamped, term.termStart);
      } else {
        final cacheKey = '${term.id}:w$clamped';
        if (!force && _weekCache.containsKey(cacheKey)) {
          raw = _weekCache[cacheKey]!;
        } else {
          final client = HnustClient(campus: state.campus, diag: diag, token: state.token);
          final kbjcmsid = await client.getKbjcmsid(cached: term.kbjcmsid);
          raw = await client.fetchWeek(week: clamped, kbjcmsid: kbjcmsid);
          _weekCache[cacheKey] = raw;
        }
      }
      final merged = applyOverlays(raw, state.overlays, term.id);
      state = state.copyWith(loading: false, currentSchedule: merged);
    } on HnustError catch (e) {
      state = state.copyWith(loading: false, error: e.message);
    } catch (e) {
      state = state.copyWith(loading: false, error: '加载课表失败：$e');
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

  Future<void> updateActiveTerm({String? termStart, int? totalWeeks}) async {
    final cur = state.activeTerm;
    final updated = cur.copyWith(termStart: termStart, totalWeeks: totalWeeks);
    state = state.copyWith(
      terms: [for (final t in state.terms) t.id == cur.id ? updated : t],
    );
    await _persist();
    await loadWeek(state.selectedWeek);
  }

  Future<void> updateReminders(ReminderSettings next) async {
    state = state.copyWith(reminders: next);
    await _persist();
  }

  Future<void> updateAppearance(PrismAppearance next) async {
    state = state.copyWith(appearance: next);
    await _persist();
  }

  /// Build all-term course summary from demo or cached weeks.
  List<Course> scanTermCourses() {
    final term = state.activeTerm;
    final seen = <String, Course>{};
    for (var w = 1; w <= term.totalWeeks; w++) {
      final raw = state.demo
          ? buildDemoWeek(w, term.termStart)
          : _weekCache['${term.id}:w$w'];
      if (raw == null) continue;
      final merged = applyOverlays(raw, state.overlays, term.id);
      for (final d in merged.days) {
        for (final c in d.courses) {
          seen.putIfAbsent('${c.name}|${c.teacher}|${c.location}', () => c);
        }
      }
    }
    return seen.values.toList();
  }
}

final appProvider = StateNotifierProvider<AppNotifier, AppState>(
  (ref) => AppNotifier(),
);
