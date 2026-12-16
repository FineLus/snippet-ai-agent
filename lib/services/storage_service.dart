import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 앱 전역 알림 상태 및 테스트 알림 발송 관리
class NotificationStore {
  static final ValueNotifier<bool> hasUnread = ValueNotifier<bool>(true);
  static final ValueNotifier<List> items = ValueNotifier<List>([
    {
      'title': '9개 주요 언론사 피드 확대 적용 완료',
      'body':
      '연합뉴스, SBS, 한국경제, 매일경제, 동아일보, 조선일보, 한겨레, 경향신문, 전자신문 뉴스를 한곳에서 받아볼 수 있습니다.',
      'time': '오늘',
      'isUnread': true,
    },
    {
      'title': '언론사별 관점 대조기 및 활동 기록 기능 안내',
      'body':
      '기사 상세 화면에서 타 언론사와 논조를 비교하고, 좋아요·댓글 남긴 기사를 북마크 탭에서 모아보세요.',
      'time': '오늘',
      'isUnread': false,
    },
  ]);

  static void addTestNotification({String? sampleHeadline}) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');

    final String bodyText =
    (sampleHeadline != null && sampleHeadline.isNotEmpty)
        ? '주요 헤드라인: "$sampleHeadline"'
        : '매일 아침 8시 주요 뉴스 브리핑 알림이 정상적으로 동작합니다.';

    final updated = List.from(items.value);
    updated.insert(0, {
      'title': '🔔 [테스트] 스니펫 주요 뉴스 알림',
      'body': bodyText,
      'time': '$hh:$mm:$ss',
      'isUnread': true,
    });
    items.value = updated;
    hasUnread.value = true;
  }

  static void markAllAsRead() {
    final updated = items.value.map((e) {
      final copy = Map.from(e as Map);
      copy['isUnread'] = false;
      return copy;
    }).toList();
    items.value = updated;
    hasUnread.value = false;
  }

  static void markSingleAsRead(int index) {
    final updated = List.from(items.value);
    if (index >= 0 && index < updated.length) {
      final copy = Map.from(updated[index] as Map);
      copy['isUnread'] = false;
      updated[index] = copy;
      items.value = updated;
      hasUnread.value = updated.any((e) => (e as Map)['isUnread'] == true);
    }
  }
}

// 기기 로컬 저장소(SharedPreferences) 관리 클래스
class LocalStorageService {
  static const String _keyDarkMode = 'snippet_dark_mode';
  static const String _keyApiKey = 'snippet_gemini_api_key';
  static const String _keyMorningNoti = 'snippet_morning_noti';
  static const String _keyNickname = 'snippet_user_nickname';
  static const String _keyShowAiSettings = 'snippet_show_ai_settings';
  static const String _keyShowNotiTest = 'snippet_show_noti_test';
  static const String _keyBookmarks = 'snippet_bookmarks';
  static const String _keyLikedArticles = 'snippet_liked_articles';
  static const String _keyCommentedArticles = 'snippet_commented_articles';
  static const String _keyReactionsMap = 'snippet_reactions_map';
  static const String _keyComments = 'snippet_comments_map';

  static Future<bool> loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyDarkMode) ?? false;
  }

  static Future<void> saveDarkMode(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDarkMode, isDark);
  }

  static Future<String> loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyApiKey) ?? '';
  }

  static Future<void> saveApiKey(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiKey, apiKey);
  }

  static Future<bool> loadMorningNotification() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyMorningNoti) ?? true;
  }

  static Future<void> saveMorningNotification(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyMorningNoti, enabled);
  }

  static Future<String> loadNickname() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyNickname) ?? '';
  }

  static Future<void> saveNickname(String nickname) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyNickname, nickname);
  }

  static Future<bool> loadShowAiSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyShowAiSettings) ?? true;
  }

  static Future<void> saveShowAiSettings(bool show) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShowAiSettings, show);
  }

  static Future<bool> loadShowNotificationTest() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyShowNotiTest) ?? true;
  }

  static Future<void> saveShowNotificationTest(bool show) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShowNotiTest, show);
  }

  static Map _serializeArticle(Map news) {
    return {
      'category': news['category'] ?? '',
      'author': news['author'] ?? '',
      'topic': news['topic'] ?? '',
      'title': news['title'] ?? '',
      'link': news['link'] ?? '',
      'timeAgo': news['timeAgo'] ?? '',
      'date': news['date'] ?? '',
      'rssLead': news['rssLead'] ?? '',
      'imageUrl': news['imageUrl'],
      'articleImages': news['articleImages'],
      'fullBody': news['fullBody'],
      'aiSummary': news['aiSummary'],
      'perspectiveComparison': news['perspectiveComparison'],
      'userCommentPreview': news['userCommentPreview'],
      'userCommentTime': news['userCommentTime'],
      'userCommentCount': news['userCommentCount'],
    };
  }

  static Future<List> _loadArticleList(
      String storageKey,
      Color fallbackColor,
      IconData fallbackIcon,
      ) async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(storageKey);
    if (rawJson == null || rawJson.isEmpty) return [];

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is List) {
        final List loaded = [];
        for (final item in decoded) {
          if (item is Map) {
            final map = Map.from(item);
            map['color'] = fallbackColor;
            map['icon'] = fallbackIcon;
            loaded.add(map);
          }
        }
        return loaded;
      }
    } catch (_) {}
    return [];
  }

  static Future<void> _saveArticleList(String storageKey, List articles) async {
    final prefs = await SharedPreferences.getInstance();
    final List serializableList = [];

    for (final item in articles) {
      if (item is Map) {
        serializableList.add(_serializeArticle(item));
      }
    }

    await prefs.setString(storageKey, jsonEncode(serializableList));
  }

  static Future<List> loadBookmarks() async {
    return _loadArticleList(
      _keyBookmarks,
      CupertinoColors.systemBlue,
      CupertinoIcons.news_solid,
    );
  }

  static Future<void> saveBookmarks(List bookmarks) async {
    await _saveArticleList(_keyBookmarks, bookmarks);
  }

  static Future<List> loadLikedArticles() async {
    return _loadArticleList(
      _keyLikedArticles,
      CupertinoColors.systemIndigo,
      CupertinoIcons.hand_thumbsup_fill,
    );
  }

  static Future<void> saveLikedArticles(List likedArticles) async {
    await _saveArticleList(_keyLikedArticles, likedArticles);
  }

  static Future<List> loadCommentedArticles() async {
    return _loadArticleList(
      _keyCommentedArticles,
      CupertinoColors.systemTeal,
      CupertinoIcons.chat_bubble_2_fill,
    );
  }

  static Future<void> saveCommentedArticles(List commentedArticles) async {
    await _saveArticleList(_keyCommentedArticles, commentedArticles);
  }

  static String articleKey(Map news) {
    final link = (news['link'] ?? '').toString().trim();
    if (link.isNotEmpty) return link;
    return (news['title'] ?? '').toString().trim();
  }

  static Future<String?> loadReactionForArticle(Map news) async {
    final key = articleKey(news);
    if (key.isEmpty) return null;

    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_keyReactionsMap);
    if (rawJson == null || rawJson.isEmpty) return null;

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map && decoded[key] is String) {
        return decoded[key] as String;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> saveReactionForArticle(Map news, String? reaction) async {
    final key = articleKey(news);
    if (key.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    Map reactionsMap = {};

    final rawJson = prefs.getString(_keyReactionsMap);
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is Map) {
          reactionsMap = Map.from(decoded);
        }
      } catch (_) {}
    }

    if (reaction == null || reaction.isEmpty) {
      reactionsMap.remove(key);
    } else {
      reactionsMap[key] = reaction;
    }

    await prefs.setString(_keyReactionsMap, jsonEncode(reactionsMap));
  }

  static Future<List> loadCommentsForArticle(Map news) async {
    final key = articleKey(news);
    if (key.isEmpty) return [];

    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_keyComments);
    if (rawJson == null || rawJson.isEmpty) return [];

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map && decoded[key] is List) {
        final List result = [];
        for (final c in decoded[key]) {
          if (c is Map) {
            result.add(Map.from(c));
          }
        }
        return result;
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveCommentsForArticle(Map news, List comments) async {
    final key = articleKey(news);
    if (key.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    Map allComments = {};

    final rawJson = prefs.getString(_keyComments);
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is Map) {
          allComments = Map.from(decoded);
        }
      } catch (_) {}
    }

    final List cleanComments = [];
    for (final c in comments) {
      if (c is Map) {
        cleanComments.add({
          'id': (c['id'] ?? '').toString(),
          'email': (c['email'] ?? '').toString(),
          'nickname': (c['nickname'] ?? '').toString(),
          'content': (c['content'] ?? '').toString(),
          'time': (c['time'] ?? '').toString(),
        });
      }
    }

    if (cleanComments.isEmpty) {
      allComments.remove(key);
    } else {
      allComments[key] = cleanComments;
    }
    await prefs.setString(_keyComments, jsonEncode(allComments));
  }
}