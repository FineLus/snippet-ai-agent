import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/news_service.dart';
import '../services/storage_service.dart';
import '../widgets/news_widgets.dart';

// [홈 탭] 9개 주요 언론사 공식 RSS 병렬 연동 + 실제 취재 사진 썸네일
class NewsHomePage extends StatefulWidget {
  final Function(Map) onToggleBookmark;
  final VoidCallback onBookmarksChanged;
  final bool Function(Map) isBookmarked;
  final Function(Map, String?) onReactionChanged;
  final Function(Map, List) onCommentsActivityChanged;
  final Function(String) onTopHeadlineLoaded;
  final GoogleSignInAccount? currentUser;
  final String nickname;
  final VoidCallback onGoToLoginScreen;
  final String apiKey;
  final Function(String) onApiKeyChanged;

  const NewsHomePage({
    super.key,
    required this.onToggleBookmark,
    required this.onBookmarksChanged,
    required this.isBookmarked,
    required this.onReactionChanged,
    required this.onCommentsActivityChanged,
    required this.onTopHeadlineLoaded,
    required this.currentUser,
    required this.nickname,
    required this.onGoToLoginScreen,
    required this.apiKey,
    required this.onApiKeyChanged,
  });

  @override
  State<NewsHomePage> createState() => _NewsHomePageState();
}

class _NewsHomePageState extends State<NewsHomePage> {
  String _selectedTopic = '전체';
  bool _isTrendingExpanded = false;
  bool _isLoading = true;
  String? _errorMessage;
  List _fetchedArticles = [];
  String _lastUpdatedText = '';
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _loadNews(_selectedTopic);
  }

  Future<void> _loadNews(String topic) async {
    final int currentToken = ++_requestToken;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _isTrendingExpanded = false;
    });

    try {
      final articles = await NewsService.fetchMultiSourceRssNews(topic);
      if (currentToken != _requestToken || !mounted) return;

      if (articles.isNotEmpty) {
        widget.onTopHeadlineLoaded(((articles.first as Map)['title'] ?? '').toString());
      }

      final now = DateTime.now();
      final hourStr = now.hour.toString().padLeft(2, '0');
      final minStr = now.minute.toString().padLeft(2, '0');

      setState(() {
        _fetchedArticles = articles;
        _lastUpdatedText = '${now.month}월 ${now.day}일 $hourStr:$minStr 기준';
        _isLoading = false;
      });

      _hydrateThumbnails(articles.take(24).toList(), currentToken);
    } catch (e) {
      if (currentToken != _requestToken || !mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _hydrateThumbnails(List articles, int token) async {
    for (int i = 0; i < articles.length; i += 5) {
      if (token != _requestToken || !mounted) return;
      final end = (i + 5 < articles.length) ? i + 5 : articles.length;
      final batch = articles.sublist(i, end);

      await Future.wait(batch.map((item) async {
        final article = item as Map;
        if (article['imageUrl'] != null) return;
        final validUrl =
        await NewsService.fetchOgImage((article['link'] ?? '').toString());
        if (validUrl != null && token == _requestToken && mounted) {
          setState(() {
            article['imageUrl'] = validUrl;
          });
        }
      }));
    }
  }

  void _navigateDetail(Map news) {
    openNewsDetail(
      context: context,
      news: news,
      isBookmarked: widget.isBookmarked,
      onToggleBookmark: (n) {
        widget.onToggleBookmark(n);
        setState(() {});
      },
      onBookmarksChanged: widget.onBookmarksChanged,
      onReactionChanged: widget.onReactionChanged,
      onCommentsActivityChanged: widget.onCommentsActivityChanged,
      currentUser: widget.currentUser,
      nickname: widget.nickname,
      onGoToLoginScreen: widget.onGoToLoginScreen,
      apiKey: widget.apiKey,
      onApiKeyChanged: widget.onApiKeyChanged,
      onReturn: () {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = CupertinoColors.systemBackground.resolveFrom(context);
    final groupedBgColor =
    CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryLabelColor =
    CupertinoColors.secondaryLabel.resolveFrom(context);
    final borderColor = CupertinoColors.systemGrey4.resolveFrom(context);

    final List trendingAll = _fetchedArticles.take(5).toList();
    final List trendingVisible =
    _isTrendingExpanded ? trendingAll : trendingAll.take(3).toList();
    final List latestList = _fetchedArticles.skip(5).take(12).toList();
    final List recommendedList = _fetchedArticles.skip(17).take(11).toList();

    return CupertinoPageScaffold(
      backgroundColor: bgColor,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bgColor,
        border: null,
        leading: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1.0,
          child: Text(
            '스니펫',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
              color: labelColor,
            ),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: () {
                Navigator.of(context).push(
                  CupertinoPageRoute(
                    builder: (context) => SearchPage(
                      initialNews: _fetchedArticles,
                      isBookmarked: widget.isBookmarked,
                      onToggleBookmark: widget.onToggleBookmark,
                      onBookmarksChanged: widget.onBookmarksChanged,
                      onReactionChanged: widget.onReactionChanged,
                      onCommentsActivityChanged:
                      widget.onCommentsActivityChanged,
                      currentUser: widget.currentUser,
                      nickname: widget.nickname,
                      onGoToLoginScreen: widget.onGoToLoginScreen,
                      apiKey: widget.apiKey,
                      onApiKeyChanged: widget.onApiKeyChanged,
                    ),
                  ),
                );
              },
              child: Icon(CupertinoIcons.search, size: 22, color: labelColor),
            ),
            CupertinoButton(
              padding: const EdgeInsets.only(left: 6, right: 2),
              onPressed: () {
                Navigator.of(context).push(
                  CupertinoPageRoute(
                      builder: (context) => const NotificationPage()),
                );
              },
              child: ValueListenableBuilder<bool>(
                valueListenable: NotificationStore.hasUnread,
                builder: (context, hasUnread, _) {
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(CupertinoIcons.bell, size: 22, color: labelColor),
                      if (hasUnread)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: CupertinoColors.systemRed,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: bgColor,
                border: Border(
                  bottom: BorderSide(
                    color: CupertinoColors.systemGrey5.resolveFrom(context),
                    width: 0.8,
                  ),
                ),
              ),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: NewsService.topics.length,
                separatorBuilder: (_, __) => const SizedBox(width: 18),
                itemBuilder: (context, index) {
                  final topic = NewsService.topics[index];
                  final isSelected = _selectedTopic == topic;
                  return GestureDetector(
                    onTap: () {
                      if (_selectedTopic != topic) {
                        setState(() => _selectedTopic = topic);
                        _loadNews(topic);
                      }
                    },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: isSelected
                                ? labelColor
                                : CupertinoColors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                      child: Text(
                        topic,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight:
                          isSelected ? FontWeight.w800 : FontWeight.w500,
                          color: isSelected ? labelColor : secondaryLabelColor,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: _isLoading
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CupertinoActivityIndicator(radius: 14),
                    const SizedBox(height: 12),
                    Text(
                      '9개 주요 언론사 뉴스를 모아오는 중...',
                      style: TextStyle(
                          fontSize: 14, color: secondaryLabelColor),
                    ),
                  ],
                ),
              )
                  : _errorMessage != null
                  ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(CupertinoIcons.wifi_exclamationmark,
                          size: 42, color: CupertinoColors.systemGrey),
                      const SizedBox(height: 12),
                      Text(_errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14,
                              color: secondaryLabelColor)),
                      const SizedBox(height: 16),
                      CupertinoButton.filled(
                        onPressed: () => _loadNews(_selectedTopic),
                        child: const Text('다시 시도'),
                      ),
                    ],
                  ),
                ),
              )
                  : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding:
                      const EdgeInsets.fromLTRB(16, 20, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Text('인기 급상승',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: CupertinoColors
                                          .systemOrange)),
                              SizedBox(width: 4),
                              Icon(CupertinoIcons.flame_fill,
                                  size: 14,
                                  color:
                                  CupertinoColors.systemOrange),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedTopic == '전체'
                                    ? '지금 많이 보는'
                                    : '$_selectedTopic 인기 뉴스',
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: labelColor),
                              ),
                              Text(_lastUpdatedText,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: secondaryLabelColor)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ...trendingVisible.map((item) =>
                              _buildTrendingItem(item as Map,
                                  labelColor, secondaryLabelColor)),
                          if (trendingAll.length > 3) ...[
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () => setState(() =>
                              _isTrendingExpanded =
                              !_isTrendingExpanded),
                              child: Container(
                                height: 44,
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  borderRadius:
                                  BorderRadius.circular(10),
                                  border: Border.all(
                                      color: borderColor, width: 0.9),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                  MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _isTrendingExpanded
                                          ? '접기'
                                          : '펼쳐서 더 보기',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: labelColor),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      _isTrendingExpanded
                                          ? CupertinoIcons.chevron_up
                                          : CupertinoIcons
                                          .chevron_down,
                                      size: 15,
                                      color: secondaryLabelColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(height: 8, color: groupedBgColor),
                    if (latestList.isNotEmpty) ...[
                      Padding(
                        padding:
                        const EdgeInsets.fromLTRB(16, 20, 16, 16),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            _buildSectionTitle(
                                _selectedTopic == '전체'
                                    ? '최신 뉴스'
                                    : '$_selectedTopic 최신 뉴스',
                                CupertinoColors.systemBlue,
                                labelColor),
                            const SizedBox(height: 14),
                            ...latestList.map((item) =>
                                _buildStandardCard(item as Map,
                                    labelColor, secondaryLabelColor)),
                          ],
                        ),
                      ),
                      Container(height: 8, color: groupedBgColor),
                    ],
                    if (recommendedList.isNotEmpty)
                      Padding(
                        padding:
                        const EdgeInsets.fromLTRB(16, 20, 16, 28),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            _buildSectionTitle(
                                _selectedTopic == '전체'
                                    ? '추천 뉴스'
                                    : '$_selectedTopic 추천 뉴스',
                                CupertinoColors.systemIndigo,
                                labelColor),
                            const SizedBox(height: 14),
                            ...recommendedList.map((item) =>
                                _buildRecommendedCard(
                                    item as Map,
                                    groupedBgColor,
                                    labelColor,
                                    secondaryLabelColor)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color barColor, Color labelColor) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
              color: barColor, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Text(title,
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: labelColor)),
      ],
    );
  }

  Widget _buildTrendingItem(
      Map news, Color labelColor, Color secondaryLabelColor) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _navigateDetail(news),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              child: Text(
                news['rank'] ?? '',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    color: labelColor),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(news['title'] ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: labelColor)),
                  const SizedBox(height: 6),
                  Text('${news['category']} · ${news['timeAgo']}',
                      style:
                      TextStyle(fontSize: 12, color: secondaryLabelColor)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            NewsThumbnailBox(news: news, size: 68),
          ],
        ),
      ),
    );
  }

  Widget _buildStandardCard(
      Map news, Color labelColor, Color secondaryLabelColor) {
    final bookmarked = widget.isBookmarked(news);
    final String lead = news['rssLead'] ?? '';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _navigateDetail(news),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
                color: CupertinoColors.systemGrey5.resolveFrom(context),
                width: 0.7),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(news['title'] ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          color: labelColor)),
                  if (lead.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(lead,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13.5,
                            height: 1.4,
                            color: secondaryLabelColor)),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('${news['category']} · ${news['timeAgo']}',
                          style: TextStyle(
                              fontSize: 12.5, color: secondaryLabelColor)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => widget.onToggleBookmark(news),
                        child: Icon(
                          bookmarked
                              ? CupertinoIcons.bookmark_fill
                              : CupertinoIcons.bookmark,
                          size: 18,
                          color: bookmarked
                              ? CupertinoColors.systemBlue
                              : secondaryLabelColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            NewsThumbnailBox(news: news, size: 76),
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendedCard(Map news, Color groupedBgColor, Color labelColor,
      Color secondaryLabelColor) {
    final bookmarked = widget.isBookmarked(news);
    final String lead = news['rssLead'] ?? '';
    final String? imageUrl = news['imageUrl'];

    return GestureDetector(
      onTap: () => _navigateDetail(news),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: groupedBgColor, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (imageUrl != null && imageUrl.isNotEmpty)
              SizedBox(
                width: double.infinity,
                height: 165,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  headers: const {'User-Agent': 'Mozilla/5.0'},
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: CupertinoColors.systemBlue.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${news['category']} · ${news['timeAgo']}',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: CupertinoColors.systemBlue),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => widget.onToggleBookmark(news),
                        child: Icon(
                          bookmarked
                              ? CupertinoIcons.bookmark_fill
                              : CupertinoIcons.bookmark,
                          size: 20,
                          color: bookmarked
                              ? CupertinoColors.systemBlue
                              : secondaryLabelColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(news['title'] ?? '',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          color: labelColor)),
                  if (lead.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(lead,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            color: secondaryLabelColor)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// [검색 화면] 디바운싱 기반 실시간 통합 뉴스 검색
class SearchPage extends StatefulWidget {
  final List initialNews;
  final bool Function(Map) isBookmarked;
  final Function(Map) onToggleBookmark;
  final VoidCallback onBookmarksChanged;
  final Function(Map, String?) onReactionChanged;
  final Function(Map, List) onCommentsActivityChanged;
  final GoogleSignInAccount? currentUser;
  final String nickname;
  final VoidCallback onGoToLoginScreen;
  final String apiKey;
  final Function(String) onApiKeyChanged;

  const SearchPage({
    super.key,
    required this.initialNews,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.onBookmarksChanged,
    required this.onReactionChanged,
    required this.onCommentsActivityChanged,
    required this.currentUser,
    required this.nickname,
    required this.onGoToLoginScreen,
    required this.apiKey,
    required this.onApiKeyChanged,
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;
  String _query = '';
  bool _isSearching = false;
  String? _searchError;
  List _searchResults = [];
  int _searchToken = 0;

  final List<String> _suggestedKeywords = [
    'AI',
    '삼성전자',
    '반도체',
    '환율',
    '손흥민',
    '우주',
    '게임',
    '부동산',
  ];

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _debounceTimer?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _searchToken++;
      setState(() {
        _isSearching = false;
        _searchResults = [];
        _searchError = null;
      });
      return;
    }
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      _runSearch(trimmed);
    });
  }

  Future<void> _runSearch(String keyword) async {
    final int currentToken = ++_searchToken;
    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final results = await NewsService.searchLiveNews(keyword);
      if (currentToken != _searchToken || !mounted) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
      _hydrateThumbnails(results.take(15).toList(), currentToken);
    } catch (_) {
      if (currentToken != _searchToken || !mounted) return;
      setState(() {
        _searchError = '검색 중 오류가 발생했습니다. 네트워크 상태를 확인해 주세요.';
        _isSearching = false;
      });
    }
  }

  Future<void> _hydrateThumbnails(List articles, int token) async {
    for (int i = 0; i < articles.length; i += 4) {
      if (token != _searchToken || !mounted) return;
      final end = (i + 4 < articles.length) ? i + 4 : articles.length;
      await Future.wait(articles.sublist(i, end).map((item) async {
        final article = item as Map;
        if (article['imageUrl'] != null) return;
        final validUrl =
        await NewsService.fetchOgImage((article['link'] ?? '').toString());
        if (validUrl != null && token == _searchToken && mounted) {
          setState(() => article['imageUrl'] = validUrl);
        }
      }));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = CupertinoColors.systemBackground.resolveFrom(context);
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryLabelColor =
    CupertinoColors.secondaryLabel.resolveFrom(context);
    final bool isEmptyQuery = _query.trim().isEmpty;

    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('뉴스 통합 검색'),
        previousPageTitle: '스니펫',
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: CupertinoSearchTextField(
                controller: _searchController,
                placeholder: '관심 키워드, 기업, 인물 검색 (예: 삼성전자, AI)',
                autofocus: true,
                onChanged: _onQueryChanged,
                onSubmitted: (val) {
                  _debounceTimer?.cancel();
                  if (val.trim().isNotEmpty) _runSearch(val.trim());
                },
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _suggestedKeywords.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final kw = _suggestedKeywords[index];
                  final isSelected = _query.trim() == kw;
                  return GestureDetector(
                    onTap: () {
                      _searchController.text = kw;
                      _searchController.selection = TextSelection.fromPosition(
                          TextPosition(offset: kw.length));
                      setState(() => _query = kw);
                      _debounceTimer?.cancel();
                      _runSearch(kw);
                    },
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color:
                        isSelected ? CupertinoColors.systemBlue : bgColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isSelected
                              ? CupertinoColors.systemBlue
                              : CupertinoColors.systemGrey4.resolveFrom(context),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        '#$kw',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color:
                          isSelected ? CupertinoColors.white : labelColor,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: isEmptyQuery
                  ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                children: [
                  Text('오늘의 주요 뉴스 바로 보기',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: secondaryLabelColor)),
                  const SizedBox(height: 12),
                  ...widget.initialNews.take(10).map((item) =>
                      _buildResultCard(item as Map, bgColor, labelColor,
                          secondaryLabelColor)),
                ],
              )
                  : _isSearching
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CupertinoActivityIndicator(radius: 14),
                    const SizedBox(height: 12),
                    Text('"${_query.trim()}" 관련 뉴스를 검색하는 중...',
                        style: TextStyle(
                            fontSize: 14,
                            color: secondaryLabelColor)),
                  ],
                ),
              )
                  : _searchError != null
                  ? Center(
                  child: Text(_searchError!,
                      style: TextStyle(color: secondaryLabelColor)))
                  : _searchResults.isEmpty
                  ? Center(
                  child: Text('"${_query.trim()}" 검색 결과가 없습니다.',
                      style: TextStyle(
                          color: secondaryLabelColor,
                          fontSize: 15)))
                  : ListView.builder(
                padding:
                const EdgeInsets.fromLTRB(16, 8, 16, 20),
                itemCount: _searchResults.length,
                itemBuilder: (context, index) =>
                    _buildResultCard(
                        _searchResults[index] as Map,
                        bgColor,
                        labelColor,
                        secondaryLabelColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(Map news, Color cardBgColor, Color labelColor,
      Color secondaryLabelColor) {
    final String lead = (news['rssLead'] ?? '').toString();
    final bool bookmarked = widget.isBookmarked(news);

    return GestureDetector(
      onTap: () => openNewsDetail(
        context: context,
        news: news,
        isBookmarked: widget.isBookmarked,
        onToggleBookmark: (n) {
          widget.onToggleBookmark(n);
          setState(() {});
        },
        onBookmarksChanged: widget.onBookmarksChanged,
        onReactionChanged: widget.onReactionChanged,
        onCommentsActivityChanged: widget.onCommentsActivityChanged,
        currentUser: widget.currentUser,
        nickname: widget.nickname,
        onGoToLoginScreen: widget.onGoToLoginScreen,
        apiKey: widget.apiKey,
        onApiKeyChanged: widget.onApiKeyChanged,
        onReturn: () {
          if (mounted) setState(() {});
        },
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: cardBgColor, borderRadius: BorderRadius.circular(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${news['category']} · ${news['timeAgo']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.systemBlue)),
                  const SizedBox(height: 5),
                  Text(news['title'] ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          height: 1.35,
                          color: labelColor)),
                  if (lead.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(lead,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: secondaryLabelColor)),
                  ],
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: () {
                        widget.onToggleBookmark(news);
                        setState(() {});
                      },
                      child: Icon(
                        bookmarked
                            ? CupertinoIcons.bookmark_fill
                            : CupertinoIcons.bookmark,
                        size: 17,
                        color: bookmarked
                            ? CupertinoColors.systemBlue
                            : secondaryLabelColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            NewsThumbnailBox(news: news, size: 68),
          ],
        ),
      ),
    );
  }
}

// [알림 센터 화면]
class NotificationPage extends StatelessWidget {
  const NotificationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cardBgColor = CupertinoColors.systemBackground.resolveFrom(context);
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryLabelColor =
    CupertinoColors.secondaryLabel.resolveFrom(context);

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('알림'),
        previousPageTitle: '스니펫',
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: NotificationStore.markAllAsRead,
          child: const Text('모두 읽음', style: TextStyle(fontSize: 14)),
        ),
      ),
      child: SafeArea(
        child: ValueListenableBuilder<List>(
          valueListenable: NotificationStore.items,
          builder: (context, notifications, _) {
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = notifications[index] as Map;
                final isUnread = item['isUnread'] == true;

                return GestureDetector(
                  onTap: () => NotificationStore.markSingleAsRead(index),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isUnread
                          ? CupertinoColors.systemBlue.withOpacity(0.08)
                          : cardBgColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          CupertinoIcons.news_solid,
                          color: isUnread
                              ? CupertinoColors.systemBlue
                              : CupertinoColors.systemGrey,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(item['title'] ?? '',
                                        style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: isUnread
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                            color: labelColor)),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(item['time'] ?? '',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: secondaryLabelColor)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(item['body'] ?? '',
                                  style: TextStyle(
                                      fontSize: 14,
                                      height: 1.4,
                                      color: secondaryLabelColor)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}