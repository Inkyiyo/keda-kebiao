class DiagLogger {
  DiagLogger({this.capacity = 400});

  /// Process-wide logger: framework error hooks (see main.dart) and the app
  /// notifier write into the same buffer, so exported logs include crashes.
  static final DiagLogger shared = DiagLogger();

  final int capacity;
  final List<String> _lines = [];

  static final List<(RegExp, String)> _masks = [
    (RegExp(r'([?&](?:password|pwd|token|ticket|execution|idToken)=)[^&\s"<>]+', caseSensitive: false), r'$1***'),
    (RegExp(r'(__RSA__)[A-Za-z0-9+/=%_-]{12,}'), r'$1***'),
    (RegExp(r'\b(\d{4})\d{6,}\b'), r'$1******'),
  ];

  static String mask(String input) {
    var out = input;
    for (final (re, rep) in _masks) {
      out = out.replaceAll(re, rep);
    }
    return out;
  }

  void record(String level, String message) {
    final now = DateTime.now();
    String p2(int n) => n.toString().padLeft(2, '0');
    String p3(int n) => n.toString().padLeft(3, '0');
    final ts = '${p2(now.hour)}:${p2(now.minute)}:${p2(now.second)}.${p3(now.millisecond)}';
    _lines.add('[$ts] $level ${mask(message)}');
    if (_lines.length > capacity) {
      _lines.removeRange(0, _lines.length - capacity);
    }
  }

  String format() => _lines.isEmpty ? '(暂无诊断日志)' : _lines.join('\n');

  void clear() => _lines.clear();
}
