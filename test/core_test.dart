import 'package:flutter_test/flutter_test.dart';
import 'package:keda_kebiao/core/diag.dart';
import 'package:keda_kebiao/core/parser.dart';
import 'package:keda_kebiao/core/schedule_engine.dart';
import 'package:keda_kebiao/models/models.dart';

void main() {
  test('parseSectionsFromClassTime handles compact and Chinese strings', () {
    expect(parseSectionsFromClassTime('30304'), (3, 4));
    expect(parseSectionsFromClassTime('0304'), (3, 4));
    expect(parseSectionsFromClassTime('03040506'), (3, 6));
    expect(parseSectionsFromClassTime('0909'), (9, 9));
    expect(parseSectionsFromClassTime('第3-4节'), (3, 4));
  });

  test('normalizeCurriculum splits across lunch and merges adjacent courses', () {
    final payload = {
      'data': [
        {
          'week': 12,
          'date': [
            {'mxrq': '2026-05-18', 'xqmc': '一'},
            {'mxrq': '2026-05-19', 'xqmc': '二'},
          ],
          'item': [
            [
              {
                'courseName': '高等数学',
                'teacherName': '刘老师',
                'location': '第八教学楼301',
                'classTime': '10102',
                'classWeek': '1-16',
              },
              {
                'courseName': '高等数学',
                'teacherName': '刘老师',
                'location': '第八教学楼301',
                'classTime': '10304',
                'classWeek': '1-16',
              },
            ],
            [
              {
                'courseName': '综合实验',
                'teacherName': '陈老师',
                'location': '计算中心B201',
                'classTime': '20306',
                'classWeek': '5-10',
              },
            ],
          ],
        }
      ],
    };

    final sched = normalizeCurriculum(payload, wantedWeek: 14);
    expect(sched.week, 14);
    expect(sched.days[0].courses.length, 1);
    expect(sched.days[0].courses.first.location, '八教301');
    expect(sched.days[0].courses.first.end, 4);
    expect(sched.days[1].courses.length, 2);
  });

  test('normalizeCurriculum falls back to flat courses array', () {
    final payload = {
      'data': [
        {
          'week': '15',
          'date': [
            {'mxrq': '2026-06-08', 'xqmc': '一'},
            {'mxrq': '2026-06-09', 'xqmc': '二'},
            {'mxrq': '2026-06-10', 'xqmc': '三'},
          ],
          'item': [],
          'courses': [
            {
              'courseName': '编译原理',
              'teacherName': '张老师',
              'location': '第九教学楼201',
              'classTime': '30304',
              'classWeek': '1-16',
            }
          ],
        }
      ],
    };

    final sched = normalizeCurriculum(payload);
    expect(sched.week, 15);
    expect(sched.days[2].courses.length, 1);
    expect(sched.days[2].courses.first.name, '编译原理');
    expect(sched.days[2].courses.first.location, '九教201');
    expect(sched.days[2].courses.first.start, 3);
    expect(sched.days[2].courses.first.end, 4);
  });

  test('applyOverlays supports add, edit, and hide + ICS export', () {
    final base = buildDemoWeek(12, '2026-03-02');
    final first = base.days[0].courses.first;
    final merged = applyOverlays(
      base,
      [
        CourseOverlay(
          id: 'hide1',
          termId: 't1',
          action: OverlayAction.hide,
          targetCourseId: first.id,
          weekRule: '12',
          weekday: 1,
        ),
        const CourseOverlay(
          id: 'add1',
          termId: 't1',
          action: OverlayAction.add,
          weekRule: '10-14',
          weekday: 1,
          name: 'Prism 自习课',
          location: '图书馆',
          start: 11,
          end: 12,
        ),
      ],
      't1',
    );
    expect(merged.days[0].courses.any((c) => c.id == first.id), isFalse);
    expect(merged.days[0].courses.any((c) => c.name == 'Prism 自习课'), isTrue);

    final ics = exportToIcs(merged, buildSections());
    expect(ics, contains('BEGIN:VCALENDAR'));
    expect(ics, contains('SUMMARY:Prism 自习课'));
  });

  test('DiagLogger masks secrets and student IDs', () {
    final diag = DiagLogger();
    diag.record('H', 'POST /login?username=2023123456&password=secret&token=abc1234567890123456');
    final out = diag.format();
    expect(out, isNot(contains('secret')));
    expect(out, isNot(contains('2023123456')));
  });
}
