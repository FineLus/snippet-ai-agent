import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../utils/news_helper.dart';

class NewsService {
  static const String _userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/126.0.0.0 Mobile Safari/537.36';

  static const List<String> topics = [
    '전체',
    '산업/테크',
    '경제/증시',
    '게임/콘텐츠',
    '우주/과학',
    '건강/라이프',
    '국제/세계',
  ];

  static final Map topicRssFeeds = {
    '전체': [
      {'url': 'https://www.yna.co.kr/rss/news.xml', 'source': '연합뉴스'},
      {
        'url': 'https://news.sbs.co.kr/news/TopicRssFeed.do?plink=RSSREADER',
        'source': 'SBS'
      },
      {'url': 'https://www.hankyung.com/feed/all-news', 'source': '한국경제'},
      {'url': 'https://www.mk.co.kr/rss/30000001/', 'source': '매일경제'},
      {'url': 'https://rss.donga.com/total.xml', 'source': '동아일보'},
      {
        'url': 'https://www.chosun.com/arc/outboundfeeds/rss/?outputType=xml',
        'source': '조선일보'
      },
      {'url': 'https://www.hani.co.kr/rss/', 'source': '한겨레'},
      {
        'url': 'https://www.khan.co.kr/rss/rssdata/total_news.xml',
        'source': '경향신문'
      },
    ],
    '산업/테크': [
      {'url': 'https://rss.etnews.com/Section901.xml', 'source': '전자신문'},
      {'url': 'https://www.hankyung.com/feed/it', 'source': '한국경제'},
      {'url': 'https://www.yna.co.kr/rss/industry.xml', 'source': '연합뉴스'},
      {'url': 'https://www.mk.co.kr/rss/50100032/', 'source': '매일경제'},
      {
        'url':
        'https://news.sbs.co.kr/news/SectionRssFeed.do?sectionId=09&plink=RSSREADER',
        'source': 'SBS'
      },
      {
        'url': 'https://www.khan.co.kr/rss/rssdata/it_news.xml',
        'source': '경향신문'
      },
    ],
    '경제/증시': [
      {'url': 'https://www.hankyung.com/feed/economy', 'source': '한국경제'},
      {'url': 'https://www.mk.co.kr/rss/30100041/', 'source': '매일경제'},
      {'url': 'https://www.mk.co.kr/rss/50200011/', 'source': '매일경제 증권'},
      {'url': 'https://www.yna.co.kr/rss/economy.xml', 'source': '연합뉴스'},
      {
        'url':
        'https://news.sbs.co.kr/news/SectionRssFeed.do?sectionId=02&plink=RSSREADER',
        'source': 'SBS'
      },
      {'url': 'https://rss.donga.com/economy.xml', 'source': '동아일보'},
      {
        'url':
        'https://www.chosun.com/arc/outboundfeeds/rss/category/economy/?outputType=xml',
        'source': '조선일보'
      },
    ],
    '게임/콘텐츠': [
      {'url': 'https://www.mk.co.kr/rss/50700001/', 'source': '매일경제'},
      {'url': 'https://rss.etnews.com/Section902.xml', 'source': '전자신문'},
      {'url': 'https://www.yna.co.kr/rss/culture.xml', 'source': '연합뉴스'},
      {'url': 'https://www.hani.co.kr/rss/culture/', 'source': '한겨레'},
      {
        'url': 'https://www.khan.co.kr/rss/rssdata/culture_news.xml',
        'source': '경향신문'
      },
      {'url': 'https://rss.donga.com/culture.xml', 'source': '동아일보'},
    ],
    '우주/과학': [
      {'url': 'https://rss.donga.com/science.xml', 'source': '동아일보'},
      {'url': 'https://www.hani.co.kr/rss/science/', 'source': '한겨레'},
      {
        'url':
        'https://news.sbs.co.kr/news/SectionRssFeed.do?sectionId=09&plink=RSSREADER',
        'source': 'SBS'
      },
      {'url': 'https://www.hankyung.com/feed/it', 'source': '한국경제'},
      {
        'url': 'https://www.khan.co.kr/rss/rssdata/it_news.xml',
        'source': '경향신문'
      },
    ],
    '건강/라이프': [
      {'url': 'https://rss.donga.com/health.xml', 'source': '동아일보'},
      {'url': 'https://www.yna.co.kr/rss/health.xml', 'source': '연합뉴스'},
      {'url': 'https://www.hankyung.com/feed/life', 'source': '한국경제'},
      {
        'url':
        'https://news.sbs.co.kr/news/SectionRssFeed.do?sectionId=08&plink=RSSREADER',
        'source': 'SBS'
      },
      {
        'url':
        'https://www.chosun.com/arc/outboundfeeds/rss/category/culture-life/?outputType=xml',
        'source': '조선일보'
      },
    ],
    '국제/세계': [
      {'url': 'https://www.yna.co.kr/rss/international.xml', 'source': '연합뉴스'},
      {
        'url':
        'https://news.sbs.co.kr/news/SectionRssFeed.do?sectionId=07&plink=RSSREADER',
        'source': 'SBS'
      },
      {'url': 'https://www.hankyung.com/feed/international', 'source': '한국경제'},
      {'url': 'https://www.mk.co.kr/rss/30300018/', 'source': '매일경제'},
      {
        'url':
        'https://www.chosun.com/arc/outboundfeeds/rss/category/international/?outputType=xml',
        'source': '조선일보'
      },
      {'url': 'https://rss.donga.com/international.xml', 'source': '동아일보'},
      {'url': 'https://www.hani.co.kr/rss/international/', 'source': '한겨레'},
    ],
  };

  static const List<Color> _palette = [
    CupertinoColors.systemBlue,
    CupertinoColors.systemIndigo,
    CupertinoColors.systemPurple,
    CupertinoColors.systemTeal,
    CupertinoColors.systemOrange,
    CupertinoColors.systemGreen,
  ];

  static const List<IconData> _icons = [
    CupertinoIcons.news_solid,
    CupertinoIcons.doc_text_fill,
    CupertinoIcons.chart_bar_fill,
    CupertinoIcons.globe,
    CupertinoIcons.device_phone_portrait,
    CupertinoIcons.bolt_fill,
  ];

  // 9개 주요 언론사 공식 RSS 병렬 수집
  static Future<List> fetchMultiSourceRssNews(String topic) async {
    final feeds = (topicRssFeeds[topic] ?? topicRssFeeds['전체']) as List;

    final results = await Future.wait(feeds.map((item) async {
      final feed = item as Map;
      final String url = (feed['url'] ?? '').toString();
      final String sourceName = (feed['source'] ?? '').toString();

      try {
        final response = await http
            .get(Uri.parse(url), headers: {'User-Agent': _userAgent})
            .timeout(const Duration(seconds: 6));

        if (response.statusCode == 200) {
          final xmlString =
          utf8.decode(response.bodyBytes, allowMalformed: true);
          final document = XmlDocument.parse(xmlString);
          final items = document.findAllElements('item').take(8).toList();

          final List outletItems = [];
          for (final rssItem in items) {
            final rawTitle =
                rssItem.findElements('title').firstOrNull?.innerText ?? '';
            final cleanTitle = NewsHelper.cleanHtmlText(rawTitle);
            if (cleanTitle.isEmpty) continue;

            final link =
                rssItem.findElements('link').firstOrNull?.innerText.trim() ??
                    '';
            final pubDate =
                rssItem.findElements('pubDate').firstOrNull?.innerText ?? '';
            final rawDescription =
                rssItem.findElements('description').firstOrNull?.innerText ??
                    '';
            final author =
                rssItem.findElements('author').firstOrNull?.innerText.trim() ??
                    '';

            outletItems.add({
              'category': sourceName,
              'author': author,
              'topic': topic == '전체' ? '주요 뉴스' : topic,
              'title': cleanTitle,
              'link': link,
              'pubDateObj': NewsHelper.parsePubDate(pubDate),
              'timeAgo': NewsHelper.formatRelativeTime(pubDate),
              'date': NewsHelper.formatDateString(pubDate),
              'rssLead': NewsHelper.cleanHtmlText(rawDescription),
              'imageUrl': _extractRssImage(rssItem, rawDescription, link),
              'articleImages': null,
              'fullBody': null,
              'aiSummary': null,
              'perspectiveComparison': null,
              'relatedOutlets': null,
              'comments': [],
            });
          }
          return outletItems;
        }
      } catch (_) {}
      return [];
    }));

    final List allMerged = [];
    final Set<String> seenTitles = {};

    for (final outletList in results) {
      for (final item in outletList) {
        final article = item as Map;
        final String titleKey = article['title'].toString();
        if (!seenTitles.contains(titleKey)) {
          seenTitles.add(titleKey);
          allMerged.add(article);
        }
      }
    }

    if (allMerged.isEmpty) {
      throw Exception('언론사 뉴스 피드를 불러오지 못했습니다. 네트워크 연결을 확인해 주세요.');
    }

    allMerged.sort((a, b) {
      final DateTime? da = (a as Map)['pubDateObj'] as DateTime?;
      final DateTime? db = (b as Map)['pubDateObj'] as DateTime?;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });

    final List balancedTop = [];
    final Set<String> usedSources = {};

    for (final item in allMerged) {
      if (balancedTop.length >= 5) break;
      final src = (item as Map)['category'].toString();
      if (!usedSources.contains(src)) {
        usedSources.add(src);
        balancedTop.add(item);
      }
    }
    for (final item in allMerged) {
      if (balancedTop.length >= 5) break;
      if (!balancedTop.contains(item)) balancedTop.add(item);
    }

    final List remaining =
    allMerged.where((a) => !balancedTop.contains(a)).take(23).toList();
    final List finalArticles = [...balancedTop, ...remaining];

    for (int i = 0; i < finalArticles.length; i++) {
      final article = finalArticles[i] as Map;
      article['rank'] = '${i + 1}';
      article['color'] = _palette[i % _palette.length];
      article['icon'] = _icons[i % _icons.length];
    }

    return finalArticles;
  }

  static String? _extractRssImage(
      XmlElement item, String rawDescription, String baseLink) {
    final encUrl = item.findElements('enclosure').firstOrNull?.getAttribute('url');
    if (encUrl != null && encUrl.isNotEmpty) {
      return NewsHelper.normalizeImageUrl(encUrl, baseLink);
    }

    for (final el in item.findAllElements('*')) {
      if (el.name.local == 'content' ||
          el.name.local == 'thumbnail' ||
          el.name.local == 'Image') {
        final mediaUrl = el.getAttribute('url') ?? el.innerText.trim();
        if (mediaUrl.isNotEmpty) {
          return NewsHelper.normalizeImageUrl(mediaUrl, baseLink);
        }
      }
    }

    if (rawDescription.isNotEmpty) {
      final frag = html_parser.parseFragment(rawDescription);
      final src = frag.querySelector('img')?.attributes['src'];
      if (src != null && src.isNotEmpty) {
        return NewsHelper.normalizeImageUrl(src, baseLink);
      }
    }
    return null;
  }

  // 개별 기사의 대표 이미지(og:image) 추출
  static Future<String?> fetchOgImage(String link) async {
    if (link.isEmpty || link.contains('news.google.com')) return null;
    try {
      final res = await http
          .get(Uri.parse(link), headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 5));

      if (res.statusCode == 200) {
        final htmlStr = utf8.decode(res.bodyBytes, allowMalformed: true);
        final doc = html_parser.parse(htmlStr);
        final ogImg = doc
            .querySelector('meta[property="og:image"]')
            ?.attributes['content'] ??
            doc
                .querySelector('meta[name="twitter:image"]')
                ?.attributes['content'];
        return NewsHelper.normalizeImageUrl(ogImg, link);
      }
    } catch (_) {}
    return null;
  }

  // 실시간 통합 뉴스 검색 (Bing + Google News RSS)
  static Future<List> searchLiveNews(String keyword) async {
    final encoded = Uri.encodeComponent(keyword);
    final bingUrl = Uri.parse(
      'https://www.bing.com/news/search?q=$encoded&format=rss&mkt=ko-KR',
    );
    final googleUrl = Uri.parse(
      'https://news.google.com/rss/search?q=$encoded&hl=ko&gl=KR&ceid=KR:ko',
    );

    final responses = await Future.wait([
      http
          .get(bingUrl, headers: {'User-Agent': 'Mozilla/5.0'})
          .catchError((_) => http.Response('', 500)),
      http
          .get(googleUrl, headers: {'User-Agent': 'Mozilla/5.0'})
          .catchError((_) => http.Response('', 500)),
    ]);

    final List combined = [];
    final Set<String> seenTitles = {};

    if (responses[0].statusCode == 200) {
      try {
        final doc = XmlDocument.parse(
            utf8.decode(responses[0].bodyBytes, allowMalformed: true));
        for (final item in doc.findAllElements('item')) {
          final cleanTitle = NewsHelper.cleanHtmlText(
              item.findElements('title').firstOrNull?.innerText.trim() ?? '');
          if (cleanTitle.isEmpty || seenTitles.contains(cleanTitle)) continue;

          final directLink = NewsHelper.extractDirectPublisherUrl(
              item.findElements('link').firstOrNull?.innerText.trim() ?? '');
          final pubDate =
              item.findElements('pubDate').firstOrNull?.innerText ?? '';
          final rawDesc =
              item.findElements('description').firstOrNull?.innerText ?? '';

          String source = '주요 언론';
          String? imageUrl;
          for (final el in item.findAllElements('*')) {
            if (el.name.local == 'Source' && el.innerText.trim().isNotEmpty) {
              source = el.innerText.trim();
            } else if ((el.name.local == 'Image' ||
                el.name.local == 'thumbnail') &&
                el.innerText.trim().isNotEmpty) {
              imageUrl = NewsHelper.normalizeImageUrl(
                  el.innerText.trim(), directLink);
            }
          }

          final idx = combined.length;
          seenTitles.add(cleanTitle);
          combined.add({
            'category': source,
            'author': '',
            'topic': keyword,
            'title': cleanTitle,
            'link': directLink,
            'timeAgo': NewsHelper.formatRelativeTime(pubDate),
            'date': NewsHelper.formatDateString(pubDate),
            'rssLead': NewsHelper.cleanHtmlText(rawDesc),
            'imageUrl': imageUrl,
            'articleImages': null,
            'fullBody': null,
            'aiSummary': null,
            'perspectiveComparison': null,
            'relatedOutlets': null,
            'comments': [],
            'color': _palette[idx % _palette.length],
            'icon': _icons[idx % _icons.length],
          });
        }
      } catch (_) {}
    }

    if (responses[1].statusCode == 200) {
      try {
        final doc = XmlDocument.parse(
            utf8.decode(responses[1].bodyBytes, allowMalformed: true));
        final items = doc.findAllElements('item').toList();

        for (int i = 0; i < items.length && combined.length < 45; i++) {
          final item = items[i];
          final sourceName =
              item.findElements('source').firstOrNull?.innerText.trim() ??
                  '주요 언론';
          String cleanTitle = NewsHelper.cleanHtmlText(
              item.findElements('title').firstOrNull?.innerText.trim() ?? '');

          if (sourceName.isNotEmpty && cleanTitle.endsWith(' - $sourceName')) {
            cleanTitle = cleanTitle.substring(
                0, cleanTitle.length - (' - $sourceName'.length));
          } else if (cleanTitle.contains(' - ')) {
            cleanTitle = cleanTitle.substring(0, cleanTitle.lastIndexOf(' - '));
          }
          if (cleanTitle.isEmpty || seenTitles.contains(cleanTitle)) continue;

          final link =
              item.findElements('link').firstOrNull?.innerText.trim() ?? '';
          final pubDate =
              item.findElements('pubDate').firstOrNull?.innerText ?? '';
          final rawDesc =
              item.findElements('description').firstOrNull?.innerText ?? '';

          final idx = combined.length;
          seenTitles.add(cleanTitle);
          combined.add({
            'category': sourceName,
            'author': '',
            'topic': keyword,
            'title': cleanTitle,
            'link': link,
            'timeAgo': NewsHelper.formatRelativeTime(pubDate),
            'date': NewsHelper.formatDateString(pubDate),
            'rssLead': NewsHelper.cleanHtmlText(rawDesc),
            'imageUrl': null,
            'articleImages': null,
            'fullBody': null,
            'aiSummary': null,
            'perspectiveComparison': null,
            'relatedOutlets': null,
            'comments': [],
            'color': _palette[idx % _palette.length],
            'icon': _icons[idx % _icons.length],
          });
        }
      } catch (_) {}
    }

    return combined;
  }

  // 원문 웹페이지에서 본문 문단 및 취재 사진·캡션 추출
  static Future<void> populateArticleDetail(Map news) async {
    String link = (news['link'] ?? '').toString();
    final String title = (news['title'] ?? '').toString();
    final String fallbackLead = (news['rssLead'] ?? '').toString();

    List fallbackImages() {
      final String? existing = news['imageUrl'];
      if (existing != null && existing.isNotEmpty) {
        return [
          {'url': existing, 'caption': ''}
        ];
      }
      return [];
    }

    if (link.isEmpty) {
      news['fullBody'] =
      fallbackLead.isNotEmpty ? fallbackLead : '기사 원문 링크를 찾을 수 없습니다.';
      news['articleImages'] = [];
      return;
    }

    if (link.contains('news.google.com')) {
      try {
        final encoded = Uri.encodeComponent(title);
        final res = await http
            .get(
          Uri.parse(
              'https://www.bing.com/news/search?q=$encoded&format=rss&mkt=ko-KR'),
          headers: {'User-Agent': 'Mozilla/5.0'},
        )
            .timeout(const Duration(seconds: 4));

        if (res.statusCode == 200) {
          final doc = XmlDocument.parse(
              utf8.decode(res.bodyBytes, allowMalformed: true));
          final rawBingLink = doc
              .findAllElements('item')
              .firstOrNull
              ?.findElements('link')
              .firstOrNull
              ?.innerText
              .trim() ??
              '';
          final direct = NewsHelper.extractDirectPublisherUrl(rawBingLink);
          if (direct.isNotEmpty && !direct.contains('bing.com')) {
            link = direct;
            news['link'] = direct;
          }
        }
      } catch (_) {}
    }

    try {
      final response = await http
          .get(Uri.parse(link), headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 7));

      if (response.statusCode == 200) {
        final htmlStr = utf8.decode(response.bodyBytes, allowMalformed: true);
        final doc = html_parser.parse(htmlStr);

        final ogImgRaw = doc
            .querySelector('meta[property="og:image"]')
            ?.attributes['content'] ??
            doc
                .querySelector('meta[name="twitter:image"]')
                ?.attributes['content'];
        final String? ogImgUrl = NewsHelper.normalizeImageUrl(ogImgRaw, link);

        doc
            .querySelectorAll(
            'script, style, iframe, footer, nav, aside, .ad, .advertisement, .share, .sns')
            .forEach((el) => el.remove());

        const List<String> selectors = [
          'article.story-news',
          '.story-news',
          '.news_cnt_detail_wrap',
          '#articletxt',
          '.arti-txt',
          '.article_txt',
          '#article_txt',
          '.text_area',
          '.article_cont_area',
          '.art_body',
          '#articleBody',
          '#dic_area',
          '#articleBodyContents',
          '#article-view-content-div',
          '.article_body',
          '.article-body',
          '.news_view',
          '.view_con',
          'article',
        ];

        var articleContainer;
        for (final sel in selectors) {
          final found = doc.querySelector(sel);
          if (found != null && found.text.trim().length > 120) {
            articleContainer = found;
            break;
          }
        }

        final targetNode = articleContainer ?? doc.body;
        final List extractedImages = [];
        final Set<String> seenUrls = {};

        if (targetNode != null) {
          for (final img in targetNode.querySelectorAll('img')) {
            final rawSrc = img.attributes['data-src'] ??
                img.attributes['data-original'] ??
                img.attributes['src'];
            final validUrl = NewsHelper.normalizeImageUrl(rawSrc, link);

            if (validUrl != null && !seenUrls.contains(validUrl)) {
              String caption = '';
              var parent = img.parent;
              for (int depth = 0; depth < 3 && parent != null; depth++) {
                final figcap =
                parent.querySelector('figcaption, .caption, .img_desc, em');
                if (figcap != null && figcap.text.trim().isNotEmpty) {
                  caption = figcap.text.replaceAll(RegExp(r'\s+'), ' ').trim();
                  break;
                }
                parent = parent.parent;
              }
              if (caption.isEmpty) {
                final altText = (img.attributes['alt'] ?? '').trim();
                if (altText.length >= 5 && altText != title) {
                  caption = altText;
                }
              }

              seenUrls.add(validUrl);
              extractedImages.add({'url': validUrl, 'caption': caption});
            }
          }
        }

        if (extractedImages.isEmpty && ogImgUrl != null) {
          extractedImages.add({'url': ogImgUrl, 'caption': ''});
        }
        if (news['imageUrl'] == null && extractedImages.isNotEmpty) {
          news['imageUrl'] = (extractedImages[0] as Map)['url'];
        }

        final List<String> paragraphs = [];
        if (targetNode != null) {
          for (final p in targetNode.querySelectorAll('p')) {
            final text = p.text.replaceAll(RegExp(r'\s+'), ' ').trim();
            if (text.length >= 20 &&
                !text.contains('무단 전재') &&
                !text.contains('재배포 금지') &&
                !text.contains('Copyright') &&
                !text.contains('ⓒ')) {
              paragraphs.add(text);
            }
          }
        }

        String extractedBody = paragraphs.join('\n\n');
        if (extractedBody.length < 100 && articleContainer != null) {
          extractedBody = articleContainer.text
              .replaceAll(RegExp(r'\n\s*\n+'), '\n\n')
              .trim();
        }

        news['articleImages'] = extractedImages;
        news['fullBody'] = extractedBody.length >= 80
            ? extractedBody
            : (fallbackLead.isNotEmpty
            ? fallbackLead
            : '이 언론사 페이지 구조상 자동 본문 추출이 제한되어 있습니다. 아래 원문 링크를 복사해 브라우저에서 확인해 주세요.');
      } else {
        news['articleImages'] = fallbackImages();
        news['fullBody'] = fallbackLead.isNotEmpty
            ? fallbackLead
            : '원문 페이지를 불러오지 못했습니다 (상태 코드: ${response.statusCode}).';
      }
    } catch (_) {
      news['articleImages'] = fallbackImages();
      news['fullBody'] =
      fallbackLead.isNotEmpty ? fallbackLead : '네트워크 오류로 원문을 불러오지 못했습니다.';
    }
  }

  // Gemini API 호출 공통 헬퍼
  static Future<String> _callGemini(String apiKey, String prompt,
      {int timeoutSec = 15}) async {
    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey',
    );

    final response = await http
        .post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt}
            ]
          }
        ],
      }),
    )
        .timeout(Duration(seconds: timeoutSec));

    if (response.statusCode == 200) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final String rawText =
          data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '';
      return rawText.replaceAll('**', '').trim();
    } else {
      final errData = jsonDecode(utf8.decode(response.bodyBytes));
      final msg =
          errData['error']?['message'] ?? '응답 코드 ${response.statusCode}';
      throw Exception(msg);
    }
  }

  // AI 핵심 3줄 요약
  static Future<String> summarizeArticle({
    required String apiKey,
    required String title,
    required String bodyText,
  }) async {
    final trimmedBody =
    bodyText.length > 4500 ? bodyText.substring(0, 4500) : bodyText;

    final prompt = '''
다음 뉴스 기사의 핵심 내용을 독자가 빠르게 파악할 수 있도록 한국어로 요약해 주세요.

[기사 제목]
$title

[기사 본문]
$trimmedBody

작성 규칙:
1. 기사의 가장 중요한 사실 3가지를 각각 '• '로 시작하는 한 문장씩 3줄로 정리하세요.
2. 마지막에 한 줄 띄우고 '💡 핵심 포인트: '로 시작하는 1문장 인사이트를 덧붙이세요.
3. 별표(**)나 샵(#) 같은 마크다운 특수기호는 사용하지 말고 깔끔한 일반 텍스트로 작성하세요.
''';

    final result = await _callGemini(apiKey, prompt, timeoutSec: 15);
    return result.isNotEmpty ? result : '요약 결과를 생성하지 못했습니다.';
  }

  // 언론사별 관점 대조 분석
  static Future compareMediaPerspectives({
    required String apiKey,
    required String title,
    required String currentSource,
    required String bodyText,
  }) async {
    final trimmedBody =
    bodyText.length > 3000 ? bodyText.substring(0, 3000) : bodyText;

    String query4 = NewsHelper.extractSearchKeywordsFromTitle(title, maxWords: 4);
    List relatedArticles =
    await _fetchRelatedOutletArticles(query4, title, currentSource);

    if (relatedArticles.length < 2) {
      final query2 =
      NewsHelper.extractSearchKeywordsFromTitle(title, maxWords: 2);
      if (query2.isNotEmpty && query2 != query4) {
        relatedArticles =
        await _fetchRelatedOutletArticles(query2, title, currentSource);
      }
    }

    final StringBuffer buffer = StringBuffer();
    if (relatedArticles.isEmpty) {
      buffer.writeln(
          '(동일 이슈의 타 언론사 보도가 실시간 검색에서 발견되지 않았습니다. 기준 기사의 논조와 반대 측 시각을 분석해 주세요.)');
    } else {
      for (int i = 0; i < relatedArticles.length; i++) {
        final art = relatedArticles[i] as Map;
        final src = art['category'] ?? '언론사';
        final t = art['title'] ?? '';
        final lead = (art['rssLead'] ?? '').toString();
        buffer.writeln('${i + 1}. [$src] $t${lead.isNotEmpty ? " - $lead" : ""}');
      }
    }

    final prompt = '''
당신은 한국 언론의 보도 논조와 프레임을 객관적으로 비교 분석하는 미디어 비평 AI입니다.
아래 [기준 기사]와 [타 언론사 관련 보도]를 대조하여, 언론사별로 어떤 관점과 강조점의 차이가 있는지 독자가 한눈에 이해할 수 있도록 분석해 주세요.

[기준 기사]
언론사: $currentSource
제목: $title
본문: $trimmedBody

[타 언론사 관련 보도]
$buffer

작성 규칙 (아래 3개 항목으로 깔끔하게 작성):
📌 공통 핵심 팩트
• 모든 언론사가 공통으로 다루는 핵심 사실을 2줄로 요약하세요.

⚖️ 언론사별 논조·관점 차이
• 각 언론사(또는 매체 성격: 경제지, 종합지, 방송사 등)가 어디에 초점(예: 기업·시장 기회 vs 노동·규제·소비자 부담, 정책 기대 vs 비판 우려 등)을 맞추고 제목·프레임을 어떻게 다르게 잡았는지 구체적인 매체명을 언급하며 3~4줄로 대조하세요.

🧭 균형 잡힌 읽기 포인트
• 이 이슈를 한쪽에 치우치지 않고 입체적으로 이해하기 위해 독자가 추가로 확인해야 할 포인트를 1~2문장으로 정리하세요.

주의사항: 별표(**)나 샵(#) 같은 마크다운 기호는 절대 사용하지 말고 깔끔한 일반 텍스트로 작성하세요.
''';

    final result = await _callGemini(apiKey, prompt, timeoutSec: 18);
    return {
      'comparison': result.isNotEmpty ? result : '관점 대조 결과를 생성하지 못했습니다.',
      'relatedOutlets': relatedArticles,
    };
  }

  static Future<List> _fetchRelatedOutletArticles(
      String keywordQuery,
      String currentTitle,
      String currentSource,
      ) async {
    final candidates = await searchLiveNews(keywordQuery);
    final List distinctOutlets = [];
    final Set<String> usedSources = {currentSource};
    final Set<String> seenTitles = {currentTitle};

    for (final item in candidates) {
      if (distinctOutlets.length >= 6) break;
      final article = item as Map;
      final src = (article['category'] ?? '').toString();
      final t = (article['title'] ?? '').toString();
      if (!seenTitles.contains(t) && !usedSources.contains(src)) {
        seenTitles.add(t);
        usedSources.add(src);
        distinctOutlets.add(article);
      }
    }

    for (final item in candidates) {
      if (distinctOutlets.length >= 6) break;
      final article = item as Map;
      final t = (article['title'] ?? '').toString();
      if (!seenTitles.contains(t)) {
        seenTitles.add(t);
        distinctOutlets.add(article);
      }
    }

    return distinctOutlets;
  }
}