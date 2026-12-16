import 'dart:io';
import 'package:html/parser.dart' as html_parser;

class NewsHelper {
  static String resolveDisplayNickname({
    required String customNickname,
    required String email,
  }) {
    if (customNickname.trim().isNotEmpty) {
      return customNickname.trim();
    }
    if (email.contains('@')) {
      final prefix = email.split('@').first.trim();
      if (prefix.isNotEmpty) return prefix;
    }
    return '익명 독자';
  }

  static String extractSearchKeywordsFromTitle(String title,
      {int maxWords = 4}) {
    final cleaned = title
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'\([^\)]*\)'), ' ')
        .replaceAll(RegExp(r'''["'‘’“”·…?!,~:;]+'''), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final tokens = cleaned
        .split(' ')
        .map((t) => t.trim())
        .where((t) => t.length >= 2)
        .toList();

    if (tokens.isEmpty) return title.trim();
    return tokens.take(maxWords).join(' ');
  }

  static String cleanHtmlText(String htmlStr) {
    if (htmlStr.isEmpty) return '';
    final fragment = html_parser.parseFragment(htmlStr);
    final text = fragment.text ?? '';
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static DateTime? parsePubDate(String pubDate) {
    final trimmed = pubDate.trim();
    if (trimmed.isEmpty) return null;

    try {
      return HttpDate.parse(trimmed).toLocal();
    } catch (_) {}

    try {
      final iso = DateTime.tryParse(trimmed);
      if (iso != null) return iso.toLocal();
    } catch (_) {}

    return null;
  }

  static String formatRelativeTime(String pubDate) {
    final parsed = parsePubDate(pubDate);
    if (parsed == null) return '최신';

    final diff = DateTime.now().difference(parsed);
    if (diff.isNegative || diff.inMinutes < 1) return '방금 전';
    if (diff.inMinutes < 60) return '${diff.inMinutes}분 전';
    if (diff.inHours < 24) return '${diff.inHours}시간 전';
    return '${diff.inDays}일 전';
  }

  static String formatDateString(String pubDate) {
    final parsed = parsePubDate(pubDate);
    if (parsed == null) return '오늘';

    final m = parsed.month.toString().padLeft(2, '0');
    final d = parsed.day.toString().padLeft(2, '0');
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '${parsed.year}.$m.$d $hh:$mm';
  }

  static String? normalizeImageUrl(String? rawUrl, String baseUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    String cleaned = rawUrl.trim();
    if (cleaned.startsWith('data:')) return null;

    try {
      if (cleaned.startsWith('//')) {
        cleaned = 'https:$cleaned';
      } else if (!cleaned.startsWith('http://') &&
          !cleaned.startsWith('https://')) {
        if (baseUrl.isNotEmpty) {
          cleaned = Uri.parse(baseUrl).resolve(cleaned).toString();
        } else {
          return null;
        }
      }

      final lower = cleaned.toLowerCase();
      if (lower.contains('logo') ||
          lower.contains('default') ||
          lower.contains('blank') ||
          lower.contains('icon') ||
          lower.contains('banner') ||
          lower.contains('btn') ||
          lower.contains('1x1')) {
        return null;
      }

      return cleaned;
    } catch (_) {
      return null;
    }
  }

  static String extractDirectPublisherUrl(String rawLink) {
    if (rawLink.isEmpty) return '';
    try {
      if (rawLink.contains('bing.com/news/apiclick')) {
        final uri = Uri.parse(rawLink);
        final target = uri.queryParameters['url'];
        if (target != null && target.startsWith('http')) {
          return target;
        }
      }
    } catch (_) {}
    return rawLink;
  }
}