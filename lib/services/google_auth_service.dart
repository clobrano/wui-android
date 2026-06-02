import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

const _calendarScope = 'https://www.googleapis.com/auth/calendar';
const _authUri = 'https://accounts.google.com/o/oauth2/auth';
const _tokenUri = 'https://oauth2.googleapis.com/token';

// Android: native Google Sign-In (no credentials.json needed).
final _googleSignIn = GoogleSignIn(scopes: [_calendarScope]);

class GoogleAuthService {
  static final GoogleAuthService instance = GoogleAuthService._();
  GoogleAuthService._();

  // Linux only: cached OAuth2 token data loaded from disk.
  _TokenData? _cached;

  bool get isSignedIn {
    if (kIsWeb) return false;
    return Platform.isAndroid
        ? _googleSignIn.currentUser != null
        : _cached != null;
  }

  // Call once at startup to restore a previous session.
  Future<void> loadStoredState() async {
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      await _googleSignIn.signInSilently();
    } else {
      _cached = await _loadStoredTokens();
    }
  }

  // Returns an authenticated http.Client, or null if not signed in.
  Future<http.Client?> getAuthClient(String credentialsPath) async {
    if (kIsWeb) return null;
    if (Platform.isAndroid) {
      return _androidAuthClient();
    } else {
      return _linuxAuthClient(credentialsPath);
    }
  }

  // Opens the sign-in flow appropriate for the current platform.
  Future<void> signIn(String credentialsPath) async {
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      await _googleSignIn.signIn();
    } else {
      await _linuxSignIn(credentialsPath);
    }
  }

  Future<void> signOut() async {
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      await _googleSignIn.signOut();
    } else {
      _cached = null;
      final file = await _tokenFile();
      if (await file.exists()) await file.delete();
    }
  }

  // ── Android ───────────────────────────────────────────────────────────────────

  Future<http.Client?> _androidAuthClient() async {
    var account = _googleSignIn.currentUser;
    account ??= await _googleSignIn.signInSilently();
    if (account == null) return null;
    return _GoogleSignInClient(account);
  }

  // ── Linux (credentials.json + HttpServer OAuth flow) ──────────────────────────

  Future<http.Client?> _linuxAuthClient(String credentialsPath) async {
    final creds = await _loadClientCredentials(credentialsPath);
    if (creds == null) return null;

    _cached ??= await _loadStoredTokens();
    if (_cached == null) return null;

    return _BearerClient(
      tokenData: _cached!,
      clientId: creds.clientId,
      clientSecret: creds.clientSecret,
      onRefresh: (updated) async {
        _cached = updated;
        await _storeTokens(updated);
      },
    );
  }

  Future<void> _linuxSignIn(String credentialsPath) async {
    final creds = await _loadClientCredentials(credentialsPath);
    if (creds == null) throw Exception('Cannot read credentials.json');

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    final redirectUri = 'http://127.0.0.1:$port';

    final authUrl = Uri.parse(_authUri).replace(queryParameters: {
      'client_id': creds.clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': _calendarScope,
      'access_type': 'offline',
      'prompt': 'consent',
    });

    if (!await launchUrl(authUrl, mode: LaunchMode.externalApplication)) {
      await server.close(force: true);
      throw Exception('Could not open browser for Google sign-in');
    }

    final code = await _waitForCode(server);
    await server.close(force: true);

    final tokens = await _exchangeCode(
      code: code,
      clientId: creds.clientId,
      clientSecret: creds.clientSecret,
      redirectUri: redirectUri,
    );
    _cached = tokens;
    await _storeTokens(tokens);
  }

  Future<String> _waitForCode(HttpServer server) async {
    final completer = Completer<String>();
    server.listen((request) async {
      final code = request.uri.queryParameters['code'];
      final error = request.uri.queryParameters['error'];
      request.response.statusCode = 200;
      request.response.headers.contentType = ContentType.html;
      request.response.write(code != null
          ? '''<!DOCTYPE html><html><head><title>WUI</title></head>
<body style="font-family:sans-serif;text-align:center;padding-top:80px">
<h2>&#10003; Signed in successfully</h2>
<p>You can close this tab and return to WUI.</p>
<script>window.close();</script>
</body></html>'''
          : '''<!DOCTYPE html><html><head><title>WUI</title></head>
<body style="font-family:sans-serif;text-align:center;padding-top:80px">
<h2>&#10007; Sign-in failed</h2><p>$error</p>
<p>You can close this tab and return to WUI.</p>
</body></html>''');
      // Await close so the browser receives the full response before we
      // shut down the server.
      await request.response.close();
      if (code != null) {
        completer.complete(code);
      } else {
        completer.completeError(Exception('OAuth error: $error'));
      }
    });
    return completer.future.timeout(const Duration(minutes: 5),
        onTimeout: () => throw TimeoutException('OAuth timed out'));
  }

  Future<_TokenData> _exchangeCode({
    required String code,
    required String clientId,
    required String clientSecret,
    required String redirectUri,
  }) async {
    final response = await http.post(
      Uri.parse(_tokenUri),
      body: {
        'code': code,
        'client_id': clientId,
        'client_secret': clientSecret,
        'redirect_uri': redirectUri,
        'grant_type': 'authorization_code',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('Token exchange failed: ${response.body}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return _TokenData(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
      expiry: DateTime.now()
          .add(Duration(seconds: (data['expires_in'] as int? ?? 3600))),
    );
  }

  Future<_ClientCredentials?> _loadClientCredentials(String path) async {
    if (path.isEmpty) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    try {
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final block = (json['installed'] ?? json['web']) as Map<String, dynamic>?;
      if (block == null) return null;
      return _ClientCredentials(
        clientId: block['client_id'] as String,
        clientSecret: block['client_secret'] as String,
      );
    } catch (_) {
      return null;
    }
  }

  Future<File> _tokenFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/calendar_token.json');
  }

  Future<_TokenData?> _loadStoredTokens() async {
    final file = await _tokenFile();
    if (!await file.exists()) return null;
    try {
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return _TokenData(
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String,
        expiry: DateTime.parse(json['expiry'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _storeTokens(_TokenData data) async {
    final file = await _tokenFile();
    await file.writeAsString(jsonEncode({
      'access_token': data.accessToken,
      'refresh_token': data.refreshToken,
      'expiry': data.expiry.toIso8601String(),
    }));
  }
}

// ── Data classes ──────────────────────────────────────────────────────────────

class _ClientCredentials {
  final String clientId;
  final String clientSecret;
  const _ClientCredentials({required this.clientId, required this.clientSecret});
}

class _TokenData {
  String accessToken;
  final String refreshToken;
  DateTime expiry;
  _TokenData({
    required this.accessToken,
    required this.refreshToken,
    required this.expiry,
  });
}

// ── Android: wraps GoogleSignInAccount, auto-refreshes via authHeaders ────────

class _GoogleSignInClient extends http.BaseClient {
  final GoogleSignInAccount _account;
  final http.Client _inner = http.Client();

  _GoogleSignInClient(this._account);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final headers = await _account.authHeaders;
    request.headers.addAll(headers);
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}

// ── Linux: Bearer token client with manual refresh ────────────────────────────

class _BearerClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  final _TokenData _tokenData;
  final String _clientId;
  final String _clientSecret;
  final Future<void> Function(_TokenData) _onRefresh;

  _BearerClient({
    required _TokenData tokenData,
    required String clientId,
    required String clientSecret,
    required Future<void> Function(_TokenData) onRefresh,
  })  : _tokenData = tokenData,
        _clientId = clientId,
        _clientSecret = clientSecret,
        _onRefresh = onRefresh;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (DateTime.now()
        .isAfter(_tokenData.expiry.subtract(const Duration(minutes: 2)))) {
      await _refresh();
    }
    request.headers['Authorization'] = 'Bearer ${_tokenData.accessToken}';
    return _inner.send(request);
  }

  Future<void> _refresh() async {
    final response = await _inner.post(
      Uri.parse(_tokenUri),
      body: {
        'client_id': _clientId,
        'client_secret': _clientSecret,
        'refresh_token': _tokenData.refreshToken,
        'grant_type': 'refresh_token',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('Token refresh failed: ${response.body}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    _tokenData.accessToken = data['access_token'] as String;
    _tokenData.expiry = DateTime.now()
        .add(Duration(seconds: (data['expires_in'] as int? ?? 3600)));
    await _onRefresh(_tokenData);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
