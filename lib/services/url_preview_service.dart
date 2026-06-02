import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class UrlPreview {
  final String title;   // formatted as "[Xm] <title>"
  final int minutes;
  final String project; // readitlater.short / .medium / .long

  const UrlPreview({
    required this.title,
    required this.minutes,
    required this.project,
  });
}

class UrlPreviewService {
  static const _ua =
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  static Future<UrlPreview?> fetch(String url) async {
    try {
      final uri = Uri.parse(url);
      final isYoutube = uri.host.contains('youtube.com') ||
          uri.host.contains('youtu.be');
      return await (isYoutube ? _fetchYoutube(url) : _fetchArticle(url));
    } catch (e, st) {
      debugPrint('[WUI] URL preview fetch failed for $url: $e\n$st');
      return null;
    }
  }

  // ── YouTube ────────────────────────────────────────────────────────────────

  static Future<UrlPreview> _fetchYoutube(String url) async {
    final html = await _get(url);
    final titleMatch =
        RegExp(r'<title>(.*?) - YouTube</title>').firstMatch(html);
    final durationMatch =
        RegExp(r'"lengthSeconds":"(\d+)"').firstMatch(html);

    final rawTitle = _decode(titleMatch?.group(1) ?? 'YouTube video');
    final seconds = int.tryParse(durationMatch?.group(1) ?? '') ?? 0;
    final minutes = (seconds / 60).ceil().clamp(1, 99999);

    return UrlPreview(
      title: '[${minutes}m] $rawTitle',
      minutes: minutes,
      project: _project(minutes),
    );
  }

  // ── Article ────────────────────────────────────────────────────────────────

  static Future<UrlPreview> _fetchArticle(String url) async {
    final html = await _get(url);
    final titleMatch =
        RegExp(r'<title[^>]*>(.*?)</title>', dotAll: true).firstMatch(html);
    final rawTitle = _decode(titleMatch?.group(1)?.trim() ?? url);

    final wordCount = _extractText(html)
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    final minutes = ((wordCount / 200) + 1).ceil().clamp(1, 99999);

    return UrlPreview(
      title: '[${minutes}m] $rawTitle',
      minutes: minutes,
      project: _project(minutes),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static String _project(int minutes) {
    if (minutes <= 10) return 'readitlater.short';
    if (minutes <= 30) return 'readitlater.medium';
    return 'readitlater.long';
  }

  static Future<String> _get(String url) async {
    final response = await http
        .get(Uri.parse(url), headers: {'User-Agent': _ua})
        .timeout(const Duration(seconds: 15));
    return response.body;
  }

  static String _extractText(String html) {
    return html
        .replaceAll(
            RegExp(r'<script[^>]*>.*?</script>', dotAll: true), ' ')
        .replaceAll(
            RegExp(r'<style[^>]*>.*?</style>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
  }

  static String _decode(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
