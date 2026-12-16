import 'package:flutter/cupertino.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../widgets/news_widgets.dart';

// 북마크 · 좋아요 · 댓글 활동 통합 관리 화면
class BookmarkPage extends StatefulWidget {
  final List bookmarkedNews;
  final List likedNews;
  final List commentedNews;
  final Function(Map) onToggleBookmark;
  final VoidCallback onBookmarksChanged;
  final Function(Map, String?) onReactionChanged;
  final Function(Map, List) onCommentsActivityChanged;
  final GoogleSignInAccount? currentUser;
  final String nickname;
  final VoidCallback onGoToLoginScreen;
  final String apiKey;
  final Function(String) onApiKeyChanged;

  const BookmarkPage({
    super.key,
    required this.bookmarkedNews,
    required this.likedNews,
    required this.commentedNews,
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
  State<BookmarkPage> createState() => _BookmarkPageState();
}

class _BookmarkPageState extends State<BookmarkPage> {
  int _selectedSegment = 0;

  bool _checkBookmarked(Map article) {
    final targetTitle = (article['title'] ?? '').toString();
    if (targetTitle.isEmpty) return false;
    return widget.bookmarkedNews
        .any((item) => ((item as Map)['title'] ?? '').toString() == targetTitle);
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = CupertinoColors.systemBackground.resolveFrom(context);
    final groupedBgColor =
    CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryLabelColor =
    CupertinoColors.secondaryLabel.resolveFrom(context);

    final List currentList = _selectedSegment == 0
        ? widget.bookmarkedNews
        : (_selectedSegment == 1 ? widget.likedNews : widget.commentedNews);

    return CupertinoPageScaffold(
      backgroundColor: groupedBgColor,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bgColor,
        middle: const Text('내 활동 및 보관함'),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: bgColor,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: _selectedSegment,
                children: {
                  0: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '북마크 (${widget.bookmarkedNews.length})',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  1: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '좋아요 (${widget.likedNews.length})',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  2: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '댓글 (${widget.commentedNews.length})',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                },
                onValueChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedSegment = value);
                  }
                },
              ),
            ),
            Expanded(
              child: currentList.isEmpty
                  ? _buildEmptyState(secondaryLabelColor)
                  : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                itemCount: currentList.length,
                itemBuilder: (context, index) {
                  final article = currentList[index] as Map;
                  return _buildArticleCard(
                    article: article,
                    cardBgColor: bgColor,
                    groupedBgColor: groupedBgColor,
                    labelColor: labelColor,
                    secondaryLabelColor: secondaryLabelColor,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(Color secondaryLabelColor) {
    final IconData icon = _selectedSegment == 0
        ? CupertinoIcons.bookmark
        : (_selectedSegment == 1
        ? CupertinoIcons.hand_thumbsup
        : CupertinoIcons.chat_bubble_2);
    final String message = _selectedSegment == 0
        ? '저장된 북마크 기사가 없습니다.'
        : (_selectedSegment == 1
        ? '좋아요를 누른 기사가 없습니다.'
        : '댓글을 남긴 기사가 없습니다.');

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 42, color: secondaryLabelColor),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: secondaryLabelColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArticleCard({
    required Map article,
    required Color cardBgColor,
    required Color groupedBgColor,
    required Color labelColor,
    required Color secondaryLabelColor,
  }) {
    final bool bookmarked = _checkBookmarked(article);
    final String commentPreview =
    (article['userCommentPreview'] ?? '').toString();
    final String commentTime = (article['userCommentTime'] ?? '').toString();
    final int commentCount = (article['userCommentCount'] is int)
        ? article['userCommentCount'] as int
        : 0;

    return GestureDetector(
      onTap: () => openNewsDetail(
        context: context,
        news: article,
        isBookmarked: _checkBookmarked,
        onToggleBookmark: (n) {
          widget.onToggleBookmark(n);
          setState(() {});
        },
        onBookmarksChanged: widget.onBookmarksChanged,
        onReactionChanged: (n, r) {
          widget.onReactionChanged(n, r);
          setState(() {});
        },
        onCommentsActivityChanged: (n, c) {
          widget.onCommentsActivityChanged(n, c);
          setState(() {});
        },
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
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NewsThumbnailBox(news: article, size: 54),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${article['category'] ?? '언론'} · ${article['timeAgo'] ?? '최신'}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: CupertinoColors.systemBlue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (article['title'] ?? '').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          color: labelColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    widget.onToggleBookmark(article);
                    setState(() {});
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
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
                ),
              ],
            ),
            if (_selectedSegment == 2 && commentPreview.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: groupedBgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          commentCount > 1
                              ? '내 최근 댓글 (총 $commentCount개)'
                              : '내 댓글',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: CupertinoColors.systemTeal,
                          ),
                        ),
                        if (commentTime.isNotEmpty)
                          Text(
                            commentTime,
                            style: TextStyle(
                              fontSize: 11,
                              color: secondaryLabelColor,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      commentPreview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: labelColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// 앱 환경설정 및 Gemini API 키 관리 화면
class SettingsPage extends StatefulWidget {
  final bool isDarkMode;
  final Function(bool) onThemeChanged;
  final GoogleSignInAccount? currentUser;
  final String nickname;
  final Function(String) onNicknameChanged;
  final bool showAiSettings;
  final Function(bool) onShowAiSettingsChanged;
  final bool showNotificationTest;
  final Function(bool) onShowNotificationTestChanged;
  final String? sampleHeadline;
  final Future<void> Function() onSignIn;
  final Future<void> Function() onSignOut;
  final VoidCallback onGoToLoginScreen;
  final String apiKey;
  final Function(String) onApiKeyChanged;

  const SettingsPage({
    super.key,
    required this.isDarkMode,
    required this.onThemeChanged,
    required this.currentUser,
    required this.nickname,
    required this.onNicknameChanged,
    required this.showAiSettings,
    required this.onShowAiSettingsChanged,
    required this.showNotificationTest,
    required this.onShowNotificationTestChanged,
    required this.sampleHeadline,
    required this.onSignIn,
    required this.onSignOut,
    required this.onGoToLoginScreen,
    required this.apiKey,
    required this.onApiKeyChanged,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  void _openTextDialog({
    required String title,
    required String description,
    required String initialValue,
    required String placeholder,
    required Function(String) onSave,
  }) {
    final controller = TextEditingController(text: initialValue);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              Text(description, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: controller,
                placeholder: placeholder,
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
            child: const Text('저장'),
            onPressed: () {
              final text = controller.text;
              Navigator.of(ctx).pop();
              onSave(text);
            },
          ),
        ],
      ),
    );
  }

  void _showTestNotification() {
    final overlay = Overlay.of(context);
    final String headline = (widget.sampleHeadline != null &&
        widget.sampleHeadline!.trim().isNotEmpty)
        ? widget.sampleHeadline!
        : '주요 언론사 실시간 핵심 뉴스 브리핑이 도착했습니다.';

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 10,
        left: 14,
        right: 14,
        child: GestureDetector(
          onTap: () {
            if (entry.mounted) entry.remove();
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CupertinoColors.systemBackground.resolveFrom(ctx),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: CupertinoColors.black.withOpacity(0.16),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: CupertinoColors.systemBlue.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(CupertinoIcons.bell_fill,
                      color: CupertinoColors.systemBlue, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '스니펫 속보 알림 (미리보기)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: CupertinoColors.systemBlue,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        headline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.label.resolveFrom(ctx),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    overlay.insert(entry);
    Future.delayed(const Duration(seconds: 3), () {
      if (entry.mounted) entry.remove();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = CupertinoColors.systemBackground.resolveFrom(context);
    final groupedBgColor =
    CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondaryLabelColor =
    CupertinoColors.secondaryLabel.resolveFrom(context);

    final bool hasApiKey = widget.apiKey.trim().isNotEmpty;
    final bool hasHiddenSections =
        !widget.showAiSettings || !widget.showNotificationTest;

    return CupertinoPageScaffold(
      backgroundColor: groupedBgColor,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bgColor,
        middle: const Text('설정'),
      ),
      child: SafeArea(
        child: ListView(
          children: [
            CupertinoListSection.insetGrouped(
              header: const Text('계정 및 프로필'),
              children: [
                CupertinoListTile(
                  leading: const Icon(CupertinoIcons.person_crop_circle_fill,
                      color: CupertinoColors.systemBlue),
                  title: Text(
                    widget.currentUser?.displayName ?? '로그인 없이 둘러보기',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    widget.currentUser?.email ?? 'Google 계정으로 로그인할 수 있습니다.',
                    style: TextStyle(fontSize: 12, color: secondaryLabelColor),
                  ),
                  trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () async {
                      if (widget.currentUser != null) {
                        await widget.onSignOut();
                      } else {
                        widget.onGoToLoginScreen();
                      }
                    },
                    child: Text(
                      widget.currentUser != null ? '로그아웃' : '로그인',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: widget.currentUser != null
                            ? CupertinoColors.systemRed
                            : CupertinoColors.systemBlue,
                      ),
                    ),
                  ),
                ),
                CupertinoListTile(
                  leading: const Icon(CupertinoIcons.tag_fill,
                      color: CupertinoColors.systemIndigo),
                  title: const Text('댓글 표시 별명'),
                  additionalInfo: Text(
                    widget.nickname.isNotEmpty ? widget.nickname : '미설정',
                    style: TextStyle(color: secondaryLabelColor),
                  ),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => _openTextDialog(
                    title: '별명 설정',
                    description: '기사 댓글 작성 시 표시할 별명을 입력하세요.',
                    initialValue: widget.nickname,
                    placeholder: '예: 테크리더',
                    onSave: widget.onNicknameChanged,
                  ),
                ),
              ],
            ),
            if (widget.showAiSettings)
              CupertinoListSection.insetGrouped(
                header: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('AI 요약 설정'),
                    GestureDetector(
                      onTap: () => widget.onShowAiSettingsChanged(false),
                      child: const Row(
                        children: [
                          Icon(CupertinoIcons.eye_slash,
                              size: 14, color: CupertinoColors.systemBlue),
                          SizedBox(width: 4),
                          Text('숨기기',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.systemBlue)),
                        ],
                      ),
                    ),
                  ],
                ),
                children: [
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.sparkles,
                        color: CupertinoColors.systemBlue),
                    title: const Text('Gemini API 키'),
                    additionalInfo: Text(
                      hasApiKey ? '등록됨' : '미설정',
                      style: TextStyle(
                          color: hasApiKey
                              ? CupertinoColors.systemGreen
                              : CupertinoColors.systemRed,
                          fontWeight: FontWeight.w600),
                    ),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => _openTextDialog(
                      title: 'Gemini API 키 설정',
                      description: 'Google AI Studio에서 발급받은 API 키를 입력하세요.',
                      initialValue: widget.apiKey,
                      placeholder: 'AIzaSy...',
                      onSave: widget.onApiKeyChanged,
                    ),
                  ),
                  if (hasApiKey)
                    CupertinoListTile(
                      leading: const Icon(CupertinoIcons.trash,
                          color: CupertinoColors.systemRed),
                      title: const Text(
                        'API 키 초기화',
                        style: TextStyle(color: CupertinoColors.systemRed),
                      ),
                      onTap: () {
                        showCupertinoDialog(
                          context: context,
                          builder: (ctx) => CupertinoAlertDialog(
                            title: const Text('API 키 초기화'),
                            content: const Text(
                                '기기에 저장된 Gemini API 키를 삭제하고 미설정 상태로 되돌리시겠습니까?'),
                            actions: [
                              CupertinoDialogAction(
                                child: const Text('취소'),
                                onPressed: () => Navigator.of(ctx).pop(),
                              ),
                              CupertinoDialogAction(
                                isDestructiveAction: true,
                                child: const Text('초기화'),
                                onPressed: () {
                                  Navigator.of(ctx).pop();
                                  widget.onApiKeyChanged('');
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            CupertinoListSection.insetGrouped(
              header: const Text('화면 및 표시'),
              children: [
                CupertinoListTile(
                  leading: const Icon(CupertinoIcons.moon_fill,
                      color: CupertinoColors.systemPurple),
                  title: const Text('다크 모드'),
                  trailing: CupertinoSwitch(
                    value: widget.isDarkMode,
                    onChanged: widget.onThemeChanged,
                  ),
                ),
                if (hasHiddenSections)
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.eye,
                        color: CupertinoColors.systemBlue),
                    title: const Text(
                      '숨긴 설정 섹션 모두 복원',
                      style: TextStyle(color: CupertinoColors.systemBlue),
                    ),
                    onTap: () {
                      widget.onShowAiSettingsChanged(true);
                      widget.onShowNotificationTestChanged(true);
                    },
                  ),
              ],
            ),
            if (widget.showNotificationTest)
              CupertinoListSection.insetGrouped(
                header: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('알림 테스트'),
                    GestureDetector(
                      onTap: () => widget.onShowNotificationTestChanged(false),
                      child: const Row(
                        children: [
                          Icon(CupertinoIcons.eye_slash,
                              size: 14, color: CupertinoColors.systemBlue),
                          SizedBox(width: 4),
                          Text('숨기기',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.systemBlue)),
                        ],
                      ),
                    ),
                  ],
                ),
                children: [
                  CupertinoListTile(
                    leading: const Icon(CupertinoIcons.bell_fill,
                        color: CupertinoColors.systemOrange),
                    title: const Text('속보 알림 미리보기 실행'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: _showTestNotification,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}