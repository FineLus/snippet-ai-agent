import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'news_service.dart';

class AgentTurnResult {
  final String replyText;
  final List<String> toolLogs;
  final List referencedArticles;

  AgentTurnResult({
    required this.replyText,
    required this.toolLogs,
    required this.referencedArticles,
  });
}

class NewsAgentService {
  // 에이전트가 사용할 수 있는 앱 내부 도구(Function Declarations) 정의
  static List get _toolDeclarations => [
    {
      'name': 'get_topic_news',
      'description':
      '국내 9개 주요 언론사의 최신 RSS 뉴스를 카테고리별로 수집합니다. 오늘의 주요 뉴스나 분야별 브리핑을 요청할 때 사용하세요.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'topic': {
            'type': 'STRING',
            'description':
            '뉴스 카테고리. 반드시 다음 중 하나를 선택: 전체, 산업/테크, 경제/증시, 게임/콘텐츠, 우주/과학, 건강/라이프, 국제/세계',
          },
        },
        'required': ['topic'],
      },
    },
    {
      'name': 'search_news',
      'description':
      '특정 키워드, 기업명, 인물, 이슈에 대한 실시간 뉴스를 통합 검색합니다. 이미지 속 주장을 팩트체크할 때도 반드시 사용하세요.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'keyword': {
            'type': 'STRING',
            'description': '검색할 핵심 키워드 (예: 삼성전자, 반도체, 환율, AI)',
          },
        },
        'required': ['keyword'],
      },
    },
    {
      'name': 'read_article_detail',
      'description':
      '앞서 수집하거나 검색한 기사 목록에서 특정 기사의 전체 본문 내용을 자세히 읽어옵니다. 팩트체크 정밀 대조나 심층 요약이 필요할 때 호출하세요.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'article_index': {
            'type': 'INTEGER',
            'description': '수집/검색 결과로 반환된 기사의 index 번호 (0부터 시작)',
          },
        },
        'required': ['article_index'],
      },
    },
    {
      'name': 'save_article_bookmark',
      'description':
      '사용자의 요청에 따라 중요한 기사를 앱의 북마크 보관함에 자동으로 저장합니다.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'article_index': {
            'type': 'INTEGER',
            'description': '북마크할 기사의 index 번호 (0부터 시작)',
          },
        },
        'required': ['article_index'],
      },
    },
    {
      'name': 'get_saved_bookmarks',
      'description':
      '사용자가 현재 앱의 북마크 탭에 저장해 둔 기사 목록을 조회합니다.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {},
      },
    },
  ];

  static const String _systemPrompt = '''
당신은 모바일 뉴스 앱 '스니펫(Snippet)'에 탑재된 멀티모달 AI 팩트체크 및 뉴스 에이전트입니다.
사용자의 텍스트 질문이나 첨부된 스크린샷·이미지를 분석하고, 제공된 도구(실시간 검색, 카테고리 수집, 기사 원문 읽기, 북마크 저장/조회)를 스스로 연속 호출해 검증된 답변을 제공하세요.

[멀티모달 팩트체크 행동 규칙]
1. 사용자가 뉴스 캡처, SNS 게시글, 통계/인포그래픽 이미지를 첨부하면 먼저 이미지 속 핵심 주장, 날짜, 수치, 인용문을 정확히 판독하세요.
2. 판독한 주장이 실제 보도와 일치하는지 확인하기 위해 반드시 search_news 도구를 호출해 관련 언론사 보도를 교차 검색하고, 필요 시 read_article_detail 도구로 본문 세부 수치까지 확인하세요.
3. 이미지 팩트체크 결과는 아래 3단계 구조로 알기 쉽게 정리하세요:
   • 이미지 속 핵심 주장: 캡처 화면이 전달하는 핵심 내용 요약
   • 언론 보도 교차 검증: 실제 주요 언론사 보도 내용 및 수치 비교
   • 팩트체크 판정: [사실 일치 / 일부 과장·맥락 누락 / 근거 부족·허위 의심] 중 하나로 판정하고 근거 설명

[일반 뉴스 및 실행 규칙]
1. 최신 뉴스나 특정 주제를 물어보면 추측하지 말고 get_topic_news 또는 search_news 도구를 먼저 호출하세요.
2. "북마크해 줘" 또는 "저장해 줘" 요청 시 관련 기사의 article_index로 save_article_bookmark 도구를 실제 호출하세요.
3. 모바일 화면 가독성을 위해 별표(**)나 샵(#) 같은 마크다운 기호는 절대 사용하지 말고 깔끔한 일반 텍스트와 불릿(•)만 사용하세요.
''';

  // 텍스트 + 선택적 이미지를 받아 도구를 자율 실행하는 멀티모달 에이전트 루프
  static Future<AgentTurnResult> runAgentTurn({
    required String apiKey,
    required String userMessage,
    Uint8List? imageBytes,
    String? imageMimeType,
    required List conversationHistory,
    required List articlePool,
    required List Function() getBookmarks,
    required bool Function(Map) isBookmarked,
    required void Function(Map) onSaveBookmark,
  }) async {
    final List<String> toolLogs = [];
    final List referencedArticles = [];

    void trackArticle(Map article) {
      final title = (article['title'] ?? '').toString();
      if (title.isEmpty) return;
      final exists = referencedArticles
          .any((a) => ((a as Map)['title'] ?? '').toString() == title);
      if (!exists) {
        referencedArticles.add(article);
      }
    }

    // 사용자 입력 파트 구성 (이미지 첨부 시 inlineData 멀티모달 파트 포함)
    final List userParts = [];
    if (imageBytes != null && imageBytes.isNotEmpty) {
      toolLogs.add('🖼️ 첨부 이미지(스크린샷) 시각 분석 시작');
      userParts.add({
        'inlineData': {
          'mimeType': imageMimeType ?? 'image/jpeg',
          'data': base64Encode(imageBytes),
        },
      });
    }
    userParts.add({'text': userMessage});

    conversationHistory.add({
      'role': 'user',
      'parts': userParts,
    });

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey',
    );

    // 최대 5단계까지 도구를 연속 호출할 수 있는 에이전트 실행 루프
    for (int step = 0; step < 5; step++) {
      final recentHistory = conversationHistory.length > 14
          ? conversationHistory.sublist(conversationHistory.length - 14)
          : conversationHistory;

      final response = await http
          .post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'systemInstruction': {
            'parts': [
              {'text': _systemPrompt}
            ],
          },
          'contents': recentHistory,
          'tools': [
            {'functionDeclarations': _toolDeclarations}
          ],
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        final errData = jsonDecode(utf8.decode(response.bodyBytes));
        final msg =
            errData['error']?['message'] ?? '응답 코드 ${response.statusCode}';
        throw Exception(msg);
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final candidateContent = data['candidates']?[0]?['content'];
      if (candidateContent == null || candidateContent['parts'] == null) {
        throw Exception('AI 응답을 해석할 수 없습니다.');
      }

      final Map modelContentMap = Map.from(candidateContent as Map);
      conversationHistory.add(modelContentMap);

      final List parts = modelContentMap['parts'] as List;
      final List functionCalls =
      parts.where((p) => p is Map && p['functionCall'] != null).toList();

      if (functionCalls.isEmpty) {
        final textBuffer = StringBuffer();
        for (final p in parts) {
          if (p is Map && p['text'] != null) {
            textBuffer.write(p['text'].toString());
          }
        }
        final cleanReply = textBuffer.toString().replaceAll('**', '').trim();
        return AgentTurnResult(
          replyText:
          cleanReply.isNotEmpty ? cleanReply : '요청하신 분석과 작업을 완료했습니다.',
          toolLogs: toolLogs,
          referencedArticles: referencedArticles,
        );
      }

      final List functionResponses = [];

      for (final part in functionCalls) {
        final fnCall = (part as Map)['functionCall'] as Map;
        final String fnName = (fnCall['name'] ?? '').toString();
        final Map args = (fnCall['args'] is Map)
            ? Map.from(fnCall['args'] as Map)
            : {};

        Map executionResult;

        if (fnName == 'get_topic_news') {
          final String rawTopic = (args['topic'] ?? '전체').toString();
          final String validTopic =
          NewsService.topics.contains(rawTopic) ? rawTopic : '전체';
          toolLogs.add('📰 [$validTopic] 주요 언론사 뉴스 수집');

          final fetched = await NewsService.fetchMultiSourceRssNews(validTopic);
          final List summaries = [];

          for (final item in fetched.take(8)) {
            final art = item as Map;
            final int idx = articlePool.length;
            articlePool.add(art);
            summaries.add({
              'article_index': idx,
              'source': art['category'] ?? '',
              'title': art['title'] ?? '',
              'timeAgo': art['timeAgo'] ?? '',
              'lead': art['rssLead'] ?? '',
            });
          }
          executionResult = {
            'topic': validTopic,
            'count': summaries.length,
            'articles': summaries,
          };
        } else if (fnName == 'search_news') {
          final String keyword = (args['keyword'] ?? '').toString().trim();
          toolLogs.add('🔍 "$keyword" 실시간 언론 보도 검색');

          final searched = await NewsService.searchLiveNews(keyword);
          final List summaries = [];

          for (final item in searched.take(8)) {
            final art = item as Map;
            final int idx = articlePool.length;
            articlePool.add(art);
            summaries.add({
              'article_index': idx,
              'source': art['category'] ?? '',
              'title': art['title'] ?? '',
              'timeAgo': art['timeAgo'] ?? '',
              'lead': art['rssLead'] ?? '',
            });
          }
          executionResult = {
            'keyword': keyword,
            'count': summaries.length,
            'articles': summaries,
          };
        } else if (fnName == 'read_article_detail') {
          final int? idx = int.tryParse('${args['article_index']}');
          if (idx != null && idx >= 0 && idx < articlePool.length) {
            final art = articlePool[idx] as Map;
            toolLogs.add('📄 원문 대조 읽기: ${art['title']}');
            trackArticle(art);

            if (art['fullBody'] == null) {
              await NewsService.populateArticleDetail(art);
            }
            final String body = (art['fullBody'] ?? '').toString();
            executionResult = {
              'article_index': idx,
              'source': art['category'] ?? '',
              'title': art['title'] ?? '',
              'body': body.length > 2500 ? body.substring(0, 2500) : body,
            };
          } else {
            executionResult = {'error': '유효하지 않은 article_index입니다.'};
          }
        } else if (fnName == 'save_article_bookmark') {
          final int? idx = int.tryParse('${args['article_index']}');
          if (idx != null && idx >= 0 && idx < articlePool.length) {
            final art = articlePool[idx] as Map;
            if (!isBookmarked(art)) {
              onSaveBookmark(art);
            }
            toolLogs.add('🔖 검증 기사 북마크 저장: ${art['title']}');
            trackArticle(art);
            executionResult = {
              'status': 'saved',
              'title': art['title'] ?? '',
              'source': art['category'] ?? '',
            };
          } else {
            executionResult = {'error': '유효하지 않은 article_index입니다.'};
          }
        } else if (fnName == 'get_saved_bookmarks') {
          final saved = getBookmarks();
          toolLogs.add('📂 저장된 북마크 조회 (${saved.length}건)');

          final List bookmarkSummaries = [];
          for (final item in saved.take(10)) {
            final art = item as Map;
            final int idx = articlePool.length;
            articlePool.add(art);
            trackArticle(art);
            bookmarkSummaries.add({
              'article_index': idx,
              'source': art['category'] ?? '',
              'title': art['title'] ?? '',
              'timeAgo': art['timeAgo'] ?? '',
              'lead': art['rssLead'] ?? '',
            });
          }
          executionResult = {
            'total_bookmarks': saved.length,
            'articles': bookmarkSummaries,
          };
        } else {
          executionResult = {'error': '알 수 없는 도구입니다: $fnName'};
        }

        functionResponses.add({
          'functionResponse': {
            'name': fnName,
            'response': executionResult,
          },
        });
      }

      conversationHistory.add({
        'role': 'user',
        'parts': functionResponses,
      });
    }

    return AgentTurnResult(
      replyText: '도구 실행 단계가 많아 작업을 마무리했습니다. 추가로 필요한 내용을 말씀해 주세요.',
      toolLogs: toolLogs,
      referencedArticles: referencedArticles,
    );
  }
}