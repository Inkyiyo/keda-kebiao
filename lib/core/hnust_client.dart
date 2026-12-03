import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:pointycastle/export.dart' as pc;

import '../models/models.dart';
import 'diag.dart';
import 'parser.dart';

const String casBase = 'https://cas-i.hnust.edu.cn';
const String pubKeyPath = '/cas/jwt/publicKey';
const String mobileUa =
    'Mozilla/5.0 (Linux; Android 13; PGT-AN10 Build/HONORPGT-AN10; wv) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/120.0.6099.230 '
    'Mobile Safari/537.36';

/// Minimal ASN.1 DER parser for SubjectPublicKeyInfo (X.509 RSA PEM).
pc.RSAPublicKey parseRsaPublicKeyFromPem(String pem) {
  final stripped = pem
      .replaceAll('-----BEGIN PUBLIC KEY-----', '')
      .replaceAll('-----END PUBLIC KEY-----', '')
      .replaceAll(RegExp(r'\s+'), '');
  final bytes = base64Decode(stripped);
  return _parseSpki(bytes);
}

pc.RSAPublicKey _parseSpki(Uint8List bytes) {
  // Find the BIT STRING (tag 0x03) inside SubjectPublicKeyInfo, then decode inner SEQUENCE { n, e }
  var offset = 0;
  (int, int, int) readTlv(Uint8List data, int pos) {
    final tag = data[pos++];
    var len = data[pos++];
    if ((len & 0x80) != 0) {
      final count = len & 0x7f;
      len = 0;
      for (var i = 0; i < count; i++) {
        len = (len << 8) | data[pos++];
      }
    }
    return (tag, pos, len);
  }

  final (_, seqStart, _) = readTlv(bytes, offset);
  final (_, algStart, algLen) = readTlv(bytes, seqStart);
  final (_, bitStart, _) = readTlv(bytes, algStart + algLen);
  // Skip unused-bits byte (0x00)
  final (_, innerSeqStart, _) = readTlv(bytes, bitStart + 1);
  final (_, nStart, nLen) = readTlv(bytes, innerSeqStart);
  final (_, eStart, eLen) = readTlv(bytes, nStart + nLen);

  BigInt toBigInt(Uint8List sub) {
    var result = BigInt.zero;
    for (final b in sub) {
      result = (result << 8) | BigInt.from(b);
    }
    return result;
  }

  final n = toBigInt(bytes.sublist(nStart, nStart + nLen));
  final e = toBigInt(bytes.sublist(eStart, eStart + eLen));
  return pc.RSAPublicKey(n, e);
}

String rsaEncryptPassword(String pem, String password) {
  final key = parseRsaPublicKeyFromPem(pem);
  final engine = pc.PKCS1Encoding(pc.RSAEngine())
    ..init(true, pc.PublicKeyParameter<pc.RSAPublicKey>(key));
  final input = Uint8List.fromList(utf8.encode(password));
  final out = engine.process(input);
  return '__RSA__${base64Encode(out)}';
}

class HnustClient {
  HnustClient({
    required this.campus,
    required this.diag,
    this.token = '',
    Map<String, String>? cookies,
  }) : _cookies = Map<String, String>.from(cookies ?? {});

  final CampusKey campus;
  final DiagLogger diag;
  String token;
  final Map<String, String> _cookies;
  final http.Client _http = http.Client();
  late final String _fpVisitorId = _randomHex(16);

  Map<String, String> get cookies => Map<String, String>.from(_cookies);

  String _randomHex(int bytes) {
    final rng = Random.secure();
    return List.generate(bytes, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Map<String, String> _headers([Map<String, String>? extra]) {
    final h = <String, String>{
      'User-Agent': mobileUa,
      'Accept-Language': 'zh-CN,zh;q=0.9',
      if (_cookies.isNotEmpty)
        'Cookie': _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
      ...?extra,
    };
    return h;
  }

  void _ingestCookies(http.BaseResponse resp) {
    final raw = resp.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return;
    for (final part in raw.split(RegExp(r',(?=\s*[A-Za-z0-9_\-]+=)'))) {
      final pair = part.split(';').first;
      final eq = pair.indexOf('=');
      if (eq > 0) {
        _cookies[pair.substring(0, eq).trim()] = pair.substring(eq + 1).trim();
      }
    }
  }

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    String? body,
    bool followRedirects = false,
  }) async {
    final req = http.Request(method, uri)
      ..followRedirects = followRedirects
      ..headers.addAll(_headers(headers));
    if (body != null) req.body = body;
    final sw = Stopwatch()..start();
    final streamed = await _http.send(req).timeout(const Duration(seconds: 20));
    final resp = await http.Response.fromStream(streamed);
    sw.stop();
    _ingestCookies(resp);
    diag.record('H', '$method $uri -> ${resp.statusCode} (${resp.bodyBytes.length}B, ${sw.elapsedMilliseconds}ms)');
    return resp;
  }

  Future<String> login(String username, String password, {String? captcha}) async {
    final user = username.trim();
    if (user.isEmpty || password.isEmpty) {
      throw HnustError('请填写学号和密码', kind: 'auth');
    }

    final loginUri = Uri.parse('$casBase/cas/login').replace(
      queryParameters: {'service': campus.loginSso},
    );
    final pageResp = await _send('GET', loginUri, followRedirects: true);
    final existing = extractTokenFromUrl(pageResp.request?.url.toString() ?? '');
    if (existing != null) {
      token = existing;
      return existing;
    }

    final execution = findExecution(pageResp.body);
    if (execution == null) {
      throw HnustError('统一认证页面结构异常，请稍后重试', kind: 'server');
    }
    diag.record('S', '拿到 execution（${execution.length} 字符）');

    final pkResp = await _send('GET', Uri.parse('$casBase$pubKeyPath'));
    final encrypted = rsaEncryptPassword(pkResp.body.trim(), password);
    diag.record('S', '密码已加密，密文 ${encrypted.length} 字符');

    final formBody = Uri(queryParameters: {
      'username': user,
      'password': encrypted,
      'execution': execution,
      '_eventId': 'submit',
      'currentMenu': '1',
      'failN': '0',
      'mfaState': '',
      'geolocation': '',
      'fpVisitorId': _fpVisitorId,
      'trustAgent': '',
      'submit1': 'Login1',
      'captcha': captcha ?? '',
    }).query;

    var resp = await _send(
      'POST',
      loginUri,
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        'Origin': casBase,
        'Referer': loginUri.toString(),
      },
      body: formBody,
      followRedirects: false,
    );

    final initialStatus = resp.statusCode;
    String? found = _pickToken(resp);
    var hops = 0;
    while (found == null && hops < 12) {
      Uri? next;
      if ({301, 302, 303, 307, 308}.contains(resp.statusCode)) {
        final loc = resp.headers['location'];
        if (loc != null && loc.isNotEmpty) {
          next = (resp.request?.url ?? loginUri).resolve(loc);
        }
      } else if (!looksLikeCasLogin(resp.body)) {
        final soft = extractSoftRedirect(resp.body);
        if (soft != null) next = (resp.request?.url ?? loginUri).resolve(soft);
      }
      if (next == null) break;
      hops++;
      diag.record('I', 'SSO 第 $hops 跳 $next');
      resp = await _send('GET', next, followRedirects: false);
      found = _pickToken(resp);
    }

    if (found == null) {
      final hint = extractLoginAlert(resp.body);
      if (isCaptchaNeeded(resp.body, hint)) {
        throw HnustError(hint ?? '需要图形验证码', kind: 'captcha', needCaptcha: true);
      }
      if ({301, 302, 303, 307}.contains(initialStatus)) {
        throw HnustError('统一认证已通过但教务落地页未返回 token，请导出诊断日志排查', kind: 'sso');
      }
      throw HnustError(hint ?? '登录失败，请检查学号与密码', kind: 'auth');
    }

    token = found;
    diag.record('S', '登录成功，拿到教务 token（${token.length} 字符），跳转 $hops 跳');

    // 落地一次，收全教务站点 Cookie（JSESSIONID），与原版 HnustClient.java 一致
    try {
      var landUri = resp.request?.url ?? loginUri;
      if ({301, 302, 303, 307, 308}.contains(resp.statusCode)) {
        final loc = resp.headers['location'];
        if (loc != null && loc.isNotEmpty) landUri = landUri.resolve(loc);
      } else {
        final soft = extractSoftRedirect(resp.body);
        if (soft != null) {
          landUri = landUri.resolve(soft);
        } else if (!landUri.toString().contains('token=')) {
          landUri = Uri.parse('${campus.baseUrl}/');
        }
      }
      await _send('GET', landUri, followRedirects: true);
    } catch (_) {}

    return found;
  }

  String? _pickToken(http.Response resp) {
    final fromUrl = extractTokenFromUrl(resp.request?.url.toString() ?? '');
    if (fromUrl != null) return fromUrl;
    final loc = resp.headers['location'];
    if (loc != null) {
      final fromLoc = extractTokenFromUrl(loc);
      if (fromLoc != null) return fromLoc;
    }
    for (final entry in _cookies.entries) {
      if (entry.key.toLowerCase().contains('token') && entry.value.length > 16) {
        return entry.value;
      }
    }
    if (resp.body.length <= 100000 && !looksLikeCasLogin(resp.body)) {
      return extractTokenFromText(resp.body);
    }
    return null;
  }

  Future<Map<String, dynamic>> _api(String path, [Map<String, String>? params]) async {
    if (token.isEmpty) throw HnustError('尚未登录', kind: 'expired');
    final uri = Uri.parse('${campus.baseUrl}$path').replace(queryParameters: params);
    final resp = await _send(
      'POST',
      uri,
      headers: {
        'token': token,
        'Accept': 'application/json, text/plain, */*',
        'Referer': '${campus.baseUrl}/',
        'X-Requested-With': 'XMLHttpRequest',
      },
      body: '',
    );
    if (resp.statusCode == 401) throw HnustError('登录状态已过期', kind: 'expired');
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final code = '${decoded['code'] ?? ''}'.trim();
    if (code == '401' || code == '-1' || code == '500') {
      final msg = cleanText(decoded['Msg'] ?? decoded['msg']);
      if (code == '401' || msg.contains('未登录') || msg.contains('非法')) {
        throw HnustError('登录状态已过期', kind: 'expired');
      }
      throw HnustError(msg.isNotEmpty ? msg : '教务系统返回错误', kind: 'server');
    }
    return decoded;
  }

  Future<String> getKbjcmsid({String? cached}) async {
    if (cached != null && cached.isNotEmpty) return cached;
    final payload = await _api('/Get_sjkbms');
    var modes = payload['data'];
    if (modes is Map) modes = [modes];
    if (modes is List) {
      for (final m in modes) {
        if (m is Map && ['1', 'true', 'True'].contains('${m['mrms'] ?? ''}'.trim())) {
          final v = m['kbjcmsid'] ?? m['kbjcmsId'];
          if (v != null && '$v'.isNotEmpty) return '$v';
        }
      }
      for (final m in modes) {
        if (m is Map) {
          final v = m['kbjcmsid'] ?? m['kbjcmsId'];
          if (v != null && '$v'.isNotEmpty) return '$v';
        }
      }
    }
    throw HnustError('未取到作息模式（kbjcmsid）', kind: 'server');
  }

  Future<WeekSchedule> fetchWeek({int? week, required String kbjcmsid}) async {
    final raw = await _api('/student/curriculum', {
      'week': week == null || week <= 0 ? '' : '$week',
      'kbjcmsid': kbjcmsid,
    });
    return normalizeCurriculum(raw, wantedWeek: week, diag: diag);
  }
}
