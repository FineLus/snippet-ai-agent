import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/news_service.dart';
import '../services/storage_service.dart';
import '../utils/news_helper.dart';
import '../widgets/news_widgets.dart';

class NewsDetailPage extends StatefulWidget {
  final Map news;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;
  final VoidCallback onBookmarksChanged;
  final Function(Map, String?) onReactionChanged;
  final Function(Map, List) onCommentsActivityChanged;
  final bool Function(Map) isArticleBookmarked;
  final Function(Map) onToggleAnyBookmark;
  final GoogleSignInAccount? currentUser;
  final String nickname;
  final VoidCallback onGoToLoginScreen;
  final String apiKey;
  final Function(String) onApiKeyChanged;

  const NewsDetailPage({
    super.key,
    required this.news,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.onBookmarksChanged,
    required this.onReactionChanged,
    required this.onCommentsActivityChanged,
    required this.isArticleBookmarked,
    required this.onToggleAnyBookmark,
    required this.currentUser,
    required this.nickname,
    required this.onGoToLoginScreen,
    required this.apiKey,
    required this.onApiKeyChanged,
  });

  @override
  State<NewsDetailPage> createState() => _NewsDetailPageState();
}

class _NewsDetailPageState extends State<NewsDetailPage> {
  late bool _currentBookmarkState;
  late String _currentApiKey;
  bool _isLoadingArticle = false;
  bool _isSummarizing = false;
  bool _isSummaryExpanded = true;
  String? _summaryError;

  bool _isComparingPerspectives = false;
  bool _isPerspectiveExpanded = true;
  String? _perspectiveError;

  String? _userReaction;
  bool _copiedLink = false;
  double _fontSize = 16.5;

  List _commentsList = [];
  final TextEditingController _commentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentBookmarkState = widget.isBookmarked;
    _currentApiKey = widget.apiKey;

    if (widget.news['comments'] is List) {
      _commentsList = List.from(widget.news['comments'] as List);
    }
    _loadSavedCommentsAndReaction();

    if (widget.news['fullBody'] == null ||
        widget.news['articleImages'] == null) {
      _loadArticleDetail();
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCommentsAndReaction() async {
    final savedComments =
    await LocalStorageService.loadCommentsForArticle(widget.news);
    final savedReaction =
    await LocalStorageService.loadReactionForArticle(widget.news);
    if (mounted) {
      setState(() {
        _commentsList = savedComments;
        widget.news['comments'] = savedComments;
        _userReaction = savedReaction;
      });
    }
  }

  Future<void> _loadArticleDetail() async {
    setState(() => _isLoadingArticle = true);
    await NewsService.populateArticleDetail(widget.news);
    if (mounted) {
      setState(() => _isLoadingArticle = false);
      if (_currentBookmarkState) widget.onBookmarksChanged();
    }
  }

  void _toggleReaction(String targetReaction) {
    HapticFeedback.lightImpact();
    final String? nextReaction =
    (_userReaction == targetReaction) ? null : targetReaction;
    setState(() => _userReaction = nextReaction);
    LocalStorageService.saveReactionForArticle(widget.news, nextReaction);
    widget.onReactionChanged(widget.news, nextReaction);
  }

  void _addComment() {
    final user = widget.currentUser;
    if (user == null) return;
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final displayNickname = NewsHelper.resolveDisplayNickname(
      customNickname: widget.nickname,
      email: user.email,
    );

    setState(() {
      _commentsList.insert(0, {
        'id': '${now.microsecondsSinceEpoch}',
        'email': user.email,
        'nickname': displayNickname,
        'content': content,
        'time': '${now.month}월 ${now.day}일 $hh:$mm',
      });
      widget.news['comments'] = _commentsList;
      _commentController.clear();
    });
    LocalStorageService.saveCommentsForArticle(widget.news, _commentsList);
    widget.onCommentsActivityChanged(widget.news, _commentsList);
    FocusScope.of(context).unfocus();
  }

  void _deleteComment(String commentId) {
    setState(() {
      _commentsList.removeWhere((item) => (item as Map)['id'] == commentId);
      widget.news['comments'] = _commentsList;
    });
    LocalStorageService.saveCommentsForArticle(widget.news, _commentsList);
    widget.onCommentsActivityChanged(widget.news, _commentsList);
  }

  void _showApiKeyDialog({VoidCallback? onKeySaved}) {
    final controller = TextEditingController(text: _currentApiKey);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Gemini API 키 입력'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              const Text(
                'Google AI Studio(aistudio.google.com)에서 발급받은 API 키를 입력하면 AI 요약 및 언론사별 관점 대조 기능을 이용할 수 있습니다.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: controller,
                placeholder: 'AIzaSy...',
                autocorrect: false,
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('취소'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('저장 후 실행'),
            onPressed: () {
              final input = controller.text.trim();
              Navigator.of(ctx).pop();
              if (input.isNotEmpty) {
                setState(() => _currentApiKey = input);
                widget.onApiKeyChanged(input);
                if (onKeySaved != null) onKeySaved();
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _runAiSummarize() async {
    if (_isLoadingArticle || _isSummarizing) return;
    if (_currentApiKey.trim().isEmpty) {
      _showApiKeyDialog(onKeySaved: _runAiSummarize);
      return;
    }

    setState(() {
      _isSummarizing = true;
      _summaryError = null;
      _isSummaryExpanded = true;
    });

    try {
      final summary = await NewsService.summarizeArticle(
        apiKey: _currentApiKey,
        title: (widget.news['title'] ?? '').toString(),
        bodyText:
        (widget.news['fullBody'] ?? widget.news['rssLead'] ?? '').toString(),
      );
      if (!mounted) return;
      setState(() {
        widget.news['aiSummary'] = summary;
        _isSummarizing = false;
      });
      if (_currentBookmarkState) widget.onBookmarksChanged();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _summaryError =
        '요약 실패: ${e.toString().replaceFirst('Exception: ', '')}';
        _isSummarizing = false;
      });
    }
  }

  Future<void> _runPerspectiveCompare() async {
    if (_isLoadingArticle || _isComparingPerspectives) return;
    if (_currentApiKey.trim().isEmpty) {
      _showApiKeyDialog(onKeySaved: _runPerspectiveCompare);
      return;
    }

    setState(() {
      _isComparingPerspectives = true;
      _perspectiveError = null;
      _isPerspectiveExpanded = true;
    });

    try {
      final result = await NewsService.compareMediaPerspectives(
        apiKey: _currentApiKey,
        title: (widget.news['title'] ?? '').toString(),
        currentSource: (widget.news['category'] ?? '기준 언론사').toString(),
        bodyText:
        (widget.news['fullBody'] ?? widget.news['rssLead'] ?? '').toString(),
      );
      if (!mounted) return;
      setState(() {
        widget.news['perspectiveComparison'] = result['comparison'];
        widget.news['relatedOutlets'] = result['relatedOutlets'];
        _isComparingPerspectives = false;
      });
      if (_currentBookmarkState) widget.onBookmarksChanged();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _perspectiveError =
        '관점 대조 실패: ${e.toString().replaceFirst('Exception: ', '')}';
        _isComparingPerspectives = false;
      });
    }
  }

  void _copyOriginalUrl() {
    final String link = (widget.news['link'] ?? '').toString();
    if (link.isEmpty) return;
    Clipboard.setData(ClipboardData(text: link));
    setState(() => _copiedLink = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedLink = false);
    });
  }

  Widget _buildPressPhoto(Map photoInfo, Color secondaryLabelColor) {
    final String url = (photoInfo['url'] ?? '').toString();
    final String caption = (photoInfo['caption'] ?? '').toString();
    if (url.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              width: double.infinity,
              fit: BoxFit.fitWidth,
              headers: const {'User-Agent': 'Mozilla/5.0'},
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          if (caption.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(caption,
                style: TextStyle(
                    fontSize: 12.5, height: 1.4, color: secondaryLabelColor)),
          ],
        ],
      ),
    );
  }

  Widget _buildAiSection(Color labelColor, Color secondaryLabelColor) {
    final String? aiSummary = widget.news['aiSummary'];
    final String? perspective = widget.news['perspectiveComparison'];
    final List relatedOutlets = (widget.news['relatedOutlets'] is List)
        ? widget.news['relatedOutlets']
        : [];

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if ((aiSummary == null && !_isSummarizing) ||
              (perspective == null && !_isComparingPerspectives))
            Row(
              children: [
                if (aiSummary == null && !_isSummarizing)
                  Expanded(
                    child: _buildAiActionBtn(
                      label: _isLoadingArticle ? '로딩 중...' : 'AI 요약',
                      icon: CupertinoIcons.sparkles,
                      color: CupertinoColors.systemBlue,
                      disabled: _isLoadingArticle,
                      secondaryLabelColor: secondaryLabelColor,
                      onTap: _runAiSummarize,
                    ),
                  ),
                if ((aiSummary == null && !_isSummarizing) &&
                    (perspective == null && !_isComparingPerspectives))
                  const SizedBox(width: 10),
                if (perspective == null && !_isComparingPerspectives)
                  Expanded(
                    child: _buildAiActionBtn(
                      label: _isLoadingArticle ? '로딩 중...' : '언론사별 관점 대조',
                      icon: CupertinoIcons.arrow_left_right_square_fill,
                      color: CupertinoColors.systemIndigo,
                      disabled: _isLoadingArticle,
                      secondaryLabelColor: secondaryLabelColor,
                      onTap: _runPerspectiveCompare,
                    ),
                  ),
              ],
            ),
          if (_isSummarizing)
            _buildLoadingBox('AI가 기사 핵심 내용을 요약하는 중...', CupertinoColors.systemBlue)
          else if (aiSummary != null)
            _buildResultCard(
              title: 'AI 핵심 요약',
              icon: CupertinoIcons.sparkles,
              color: CupertinoColors.systemBlue,
              content: aiSummary,
              isExpanded: _isSummaryExpanded,
              labelColor: labelColor,
              onRefresh: _runAiSummarize,
              onToggleExpand: () =>
                  setState(() => _isSummaryExpanded = !_isSummaryExpanded),
            ),
          if (_isComparingPerspectives)
            _buildLoadingBox('타 언론사 보도를 수집해 논조 차이를 분석하는 중...',
                CupertinoColors.systemIndigo)
          else if (perspective != null)
            _buildResultCard(
              title: '언론사별 관점 대조',
              icon: CupertinoIcons.arrow_left_right_square_fill,
              color: CupertinoColors.systemIndigo,
              content: perspective,
              isExpanded: _isPerspectiveExpanded,
              labelColor: labelColor,
              onRefresh: _runPerspectiveCompare,
              onToggleExpand: () => setState(
                      () => _isPerspectiveExpanded = !_isPerspectiveExpanded),
              extraContent: relatedOutlets.isEmpty
                  ? null
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 14),
                  Container(
                      height: 1,
                      color: CupertinoColors.systemIndigo
                          .withOpacity(0.18)),
                  const SizedBox(height: 12),
                  Text('대조에 반영된 타 언론사 기사 (${relatedOutlets.length}건)',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: CupertinoColors.systemIndigo)),
                  const SizedBox(height: 8),
                  ...relatedOutlets.map((item) {
                    final related = item as Map;
                    return GestureDetector(
                      onTap: () => openNewsDetail(
                        context: context,
                        news: related,
                        isBookmarked: widget.isArticleBookmarked,
                        onToggleBookmark: (n) {
                          widget.onToggleAnyBookmark(n);
                          setState(() {});
                        },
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
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: CupertinoColors.systemBackground
                              .resolveFrom(context)
                              .withOpacity(0.8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: CupertinoColors.systemIndigo
                                    .withOpacity(0.14),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                  (related['category'] ?? '언론')
                                      .toString(),
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color:
                                      CupertinoColors.systemIndigo)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                  (related['title'] ?? '').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: labelColor)),
                            ),
                            Icon(CupertinoIcons.chevron_right,
                                size: 13, color: secondaryLabelColor),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          if (_summaryError != null || _perspectiveError != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(_perspectiveError ?? _summaryError ?? '',
                      style: const TextStyle(
                          fontSize: 12.5, color: CupertinoColors.systemRed)),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.only(left: 8),
                  minSize: 24,
                  onPressed: () => _showApiKeyDialog(),
                  child: const Text('키 재설정', style: TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAiActionBtn({
    required String label,
    required IconData icon,
    required Color color,
    required bool disabled,
    required Color secondaryLabelColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: disabled
              ? CupertinoColors.systemGrey5.resolveFrom(context)
              : color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: disabled
                  ? CupertinoColors.transparent
                  : color.withOpacity(0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: disabled ? secondaryLabelColor : color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: disabled ? secondaryLabelColor : color)),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingBox(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CupertinoActivityIndicator(),
            const SizedBox(width: 10),
            Flexible(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: color)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard({
    required String title,
    required IconData icon,
    required Color color,
    required String content,
    required bool isExpanded,
    required Color labelColor,
    required VoidCallback onRefresh,
    required VoidCallback onToggleExpand,
    Widget? extraContent,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(title,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: color)),
                const Spacer(),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minSize: 24,
                  onPressed: onRefresh,
                  child: Icon(CupertinoIcons.refresh, size: 16, color: color),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.only(left: 4),
                  minSize: 24,
                  onPressed: onToggleExpand,
                  child: Icon(
                      isExpanded
                          ? CupertinoIcons.chevron_up
                          : CupertinoIcons.chevron_down,
                      size: 16,
                      color: color),
                ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 12),
              Text(content,
                  style: TextStyle(
                      fontSize: 14.5, height: 1.65, color: labelColor)),
              if (extraContent != null) extraContent,
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReactionBar(
      Color groupedBgColor, Color labelColor, Color secondaryLabelColor) {
    final bool isLiked = _userReaction == 'like';
    final bool isDisliked = _userReaction == 'dislike';

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
          color: groupedBgColor, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Text('이 기사에 대한 의견을 남겨주세요',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: secondaryLabelColor)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildReactionBtn(
                  active: isLiked,
                  activeColor: CupertinoColors.systemBlue,
                  icon: isLiked
                      ? CupertinoIcons.hand_thumbsup_fill
                      : CupertinoIcons.hand_thumbsup,
                  label: isLiked ? '좋아요 1' : '좋아요',
                  labelColor: labelColor,
                  onTap: () => _toggleReaction('like'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildReactionBtn(
                  active: isDisliked,
                  activeColor: CupertinoColors.systemRed,
                  icon: isDisliked
                      ? CupertinoIcons.hand_thumbsdown_fill
                      : CupertinoIcons.hand_thumbsdown,
                  label: isDisliked ? '싫어요 1' : '싫어요',
                  labelColor: labelColor,
                  onTap: () => _toggleReaction('dislike'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReactionBtn({
    required bool active,
    required Color activeColor,
    required IconData icon,
    required String label,
    required Color labelColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: active
              ? activeColor
              : CupertinoColors.systemBackground.resolveFrom(context),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
              color: active
                  ? activeColor
                  : CupertinoColors.systemGrey4.resolveFrom(context)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 18, color: active ? CupertinoColors.white : activeColor),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: active ? CupertinoColors.white : labelColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentsSection(
      Color groupedBgColor, Color labelColor, Color secondaryLabelColor) {
    final user = widget.currentUser;
    final bool isLoggedIn = user != null;
    final String myNickname = isLoggedIn
        ? NewsHelper.resolveDisplayNickname(
        customNickname: widget.nickname, email: user.email)
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(CupertinoIcons.chat_bubble_2_fill,
                size: 20, color: CupertinoColors.systemBlue),
            const SizedBox(width: 8),
            Text('댓글 ${_commentsList.length}',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: labelColor)),
          ],
        ),
        const SizedBox(height: 14),
        if (isLoggedIn)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: groupedBgColor, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(CupertinoIcons.person_crop_circle_fill,
                        size: 16, color: CupertinoColors.systemBlue),
                    const SizedBox(width: 6),
                    Text(myNickname,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: labelColor)),
                  ],
                ),
                const SizedBox(height: 8),
                CupertinoTextField(
                  controller: _commentController,
                  placeholder: '기사에 대한 의견을 남겨보세요...',
                  minLines: 2,
                  maxLines: 4,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color:
                    CupertinoColors.systemBackground.resolveFrom(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: CupertinoColors.systemGrey4.resolveFrom(context),
                        width: 0.8),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: CupertinoButton(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    color: CupertinoColors.systemBlue,
                    borderRadius: BorderRadius.circular(10),
                    minSize: 34,
                    onPressed: _addComment,
                    child: const Text('등록',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: CupertinoColors.white)),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: groupedBgColor, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Text('댓글 작성은 로그인 후 이용할 수 있습니다.',
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: secondaryLabelColor)),
                const SizedBox(height: 10),
                CupertinoButton(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  color: CupertinoColors.systemBlue.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                  minSize: 34,
                  onPressed: widget.onGoToLoginScreen,
                  child: const Text('Google 계정으로 로그인하기',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: CupertinoColors.systemBlue)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (_commentsList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
                child: Text('아직 작성된 댓글이 없습니다.',
                    style:
                    TextStyle(fontSize: 14, color: secondaryLabelColor))),
          )
        else
          ..._commentsList.map((item) {
            final comment = item as Map;
            final String writerEmail = (comment['email'] ?? '').toString();
            final bool isMine = user != null && user.email == writerEmail;
            final String shownName = isMine
                ? myNickname
                : NewsHelper.resolveDisplayNickname(
                customNickname: (comment['nickname'] ?? '').toString(),
                email: writerEmail);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: groupedBgColor,
                  borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(CupertinoIcons.person_crop_circle,
                          size: 16, color: CupertinoColors.systemGrey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(shownName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: labelColor)),
                      ),
                      Text((comment['time'] ?? '').toString(),
                          style: TextStyle(
                              fontSize: 11.5, color: secondaryLabelColor)),
                      if (isMine) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () =>
                              _deleteComment((comment['id'] ?? '').toString()),
                          child: const Text('삭제',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.systemRed)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text((comment['content'] ?? '').toString(),
                      style: TextStyle(
                          fontSize: 14.5, height: 1.45, color: labelColor)),
                ],
              ),
            );
          }),
      ],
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

    final String fullBody =
    (widget.news['fullBody'] ?? widget.news['rssLead'] ?? '').toString();
    final String author = (widget.news['author'] ?? '').toString();
    final String link = (widget.news['link'] ?? '').toString();
    final String? mainImg = widget.news['imageUrl'];
    final List articleImages = widget.news['articleImages'] ??
        (mainImg != null && mainImg.isNotEmpty
            ? [
          {'url': mainImg, 'caption': ''}
        ]
            : []);

    final List<String> paragraphs = fullBody
        .split('\n\n')
        .where((p) => p.trim().isNotEmpty)
        .toList();

    return CupertinoPageScaffold(
      backgroundColor: bgColor,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bgColor,
        middle: const Text('기사 원문'),
        previousPageTitle: '뒤로',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: () => setState(
                      () => _fontSize = _fontSize >= 19.0 ? 15.0 : _fontSize + 1.5),
              child: Text('가가',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: labelColor)),
            ),
            GestureDetector(
              onTap: () {
                widget.onToggleBookmark();
                setState(() => _currentBookmarkState = !_currentBookmarkState);
              },
              child: Icon(
                _currentBookmarkState
                    ? CupertinoIcons.bookmark_fill
                    : CupertinoIcons.bookmark,
                size: 22,
              ),
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: CupertinoColors.systemBlue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6)),
                    child: Text(widget.news['category'] ?? '언론사',
                        style: const TextStyle(
                            color: CupertinoColors.systemBlue,
                            fontSize: 13,
                            fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 10),
                  Text(
                      '${widget.news['date'] ?? ''} · ${widget.news['timeAgo'] ?? ''}',
                      style:
                      TextStyle(color: secondaryLabelColor, fontSize: 13)),
                ],
              ),
              const SizedBox(height: 14),
              Text(widget.news['title'] ?? '',
                  style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                      color: labelColor)),
              if (author.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('작성: $author',
                    style: TextStyle(fontSize: 13, color: secondaryLabelColor)),
              ],
              const SizedBox(height: 18),
              Container(
                  height: 1,
                  color: CupertinoColors.systemGrey5.resolveFrom(context)),
              const SizedBox(height: 16),
              _buildAiSection(labelColor, secondaryLabelColor),
              if (_isLoadingArticle)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Column(
                      children: [
                        const CupertinoActivityIndicator(radius: 13),
                        const SizedBox(height: 12),
                        Text('기사 원문과 취재 사진을 불러오는 중...',
                            style: TextStyle(
                                fontSize: 14, color: secondaryLabelColor)),
                      ],
                    ),
                  ),
                )
              else ...[
                if (articleImages.isNotEmpty)
                  _buildPressPhoto(
                      articleImages[0] as Map, secondaryLabelColor),
                for (int i = 0; i < paragraphs.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(paragraphs[i],
                        style: TextStyle(
                            fontSize: _fontSize,
                            height: 1.8,
                            color: labelColor)),
                  ),
                  if (i == 1 && articleImages.length > 1)
                    for (int j = 1; j < articleImages.length && j < 4; j++)
                      _buildPressPhoto(
                          articleImages[j] as Map, secondaryLabelColor),
                ],
              ],
              const SizedBox(height: 12),
              _buildReactionBar(
                  groupedBgColor, labelColor, secondaryLabelColor),
              const SizedBox(height: 16),
              if (link.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: groupedBgColor,
                      borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('원문 출처 (${widget.news['category']})',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: secondaryLabelColor)),
                            const SizedBox(height: 4),
                            Text(link,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12, color: secondaryLabelColor)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        color: CupertinoColors.systemBlue,
                        borderRadius: BorderRadius.circular(8),
                        onPressed: _copyOriginalUrl,
                        child: Text(_copiedLink ? '복사됨 ✓' : '링크 복사',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: CupertinoColors.white)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              Container(
                  height: 1,
                  color: CupertinoColors.systemGrey5.resolveFrom(context)),
              const SizedBox(height: 22),
              _buildCommentsSection(
                  groupedBgColor, labelColor, secondaryLabelColor),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}