import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import '../services/agent_service.dart';
import '../widgets/news_widgets.dart';

class _AgentChatMessage {
  final bool isUser;
  final String text;
  final Uint8List? imageBytes;
  final List<String> toolLogs;
  final List articles;
  final bool isError;

  _AgentChatMessage({
    required this.isUser,
    required this.text,
    this.imageBytes,
    this.toolLogs = const [],
    this.articles = const [],
    this.isError = false,
  });
}

class AgentChatPage extends StatefulWidget {
  final List bookmarkedNews;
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

  const AgentChatPage({
    super.key,
    required this.bookmarkedNews,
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
  State<AgentChatPage> createState() => _AgentChatPageState();
}

class _AgentChatPageState extends State<AgentChatPage> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  final List<_AgentChatMessage> _messages = [];
  final List _apiHistory = [];
  final List _articlePool = [];

  Uint8List? _pendingImageBytes;
  String? _pendingImageMime;
  bool _isRunning = false;
  late String _currentApiKey;

  final List<String> _quickPrompts = [
    '오늘 경제/증시 핵심 뉴스 3줄 브리핑해 줘',
    'AI 반도체 최신 뉴스 찾아서 중요한 기사 2개 북마크해 줘',
    '내가 저장한 북마크 기사들 핵심만 요약해 줘',
    '오늘 산업/테크 주요 이슈 원문 읽고 정리해 줘',
  ];

  @override
  void initState() {
    super.initState();
    _currentApiKey = widget.apiKey;
  }

  @override
  void didUpdateWidget(covariant AgentChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.apiKey != oldWidget.apiKey) {
      _currentApiKey = widget.apiKey;
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _resetSession() {
    setState(() {
      _messages.clear();
      _apiHistory.clear();
      _articlePool.clear();
      _pendingImageBytes = null;
      _pendingImageMime = null;
      _isRunning = false;
    });
  }

  Future<void> _pickScreenshotImage() async {
    if (_isRunning) return;
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final lowerPath = picked.path.toLowerCase();
      final mime = lowerPath.endsWith('.png') ? 'image/png' : 'image/jpeg';

      if (mounted) {
        setState(() {
          _pendingImageBytes = bytes;
          _pendingImageMime = mime;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_AgentChatMessage(
          isUser: false,
          text: '이미지를 불러오지 못했습니다: $e',
          isError: true,
        ));
      });
    }
  }

  void _showApiKeyDialog({String? pendingPrompt}) {
    final controller = TextEditingController(text: _currentApiKey);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Gemini API 키 필요'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              const Text(
                '멀티모달 AI 에이전트를 실행하려면 Google AI Studio에서 발급받은 Gemini API 키가 필요합니다.',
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
                if (pendingPrompt != null || _pendingImageBytes != null) {
                  _sendMessage(pendingPrompt);
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _sendMessage([String? presetText]) async {
    if (_isRunning) return;

    final Uint8List? attachedImage = _pendingImageBytes;
    final String? attachedMime = _pendingImageMime;
    String text = (presetText ?? _inputController.text).trim();

    if (text.isEmpty && attachedImage == null) return;

    // 이미지만 첨부하고 텍스트를 비운 경우 자동으로 팩트체크 프롬프트 적용
    if (text.isEmpty && attachedImage != null) {
      text = '첨부한 이미지(스크린샷)의 핵심 주장과 내용을 판독하고, 실제 주요 언론사 보도를 검색해 팩트체크해 줘.';
    }

    if (_currentApiKey.trim().isEmpty) {
      _showApiKeyDialog(pendingPrompt: text);
      return;
    }

    if (presetText == null) {
      _inputController.clear();
    }
    FocusScope.of(context).unfocus();

    setState(() {
      _messages.add(_AgentChatMessage(
        isUser: true,
        text: text,
        imageBytes: attachedImage,
      ));
      _pendingImageBytes = null;
      _pendingImageMime = null;
      _isRunning = true;
    });
    _scrollToBottom();

    try {
      final result = await NewsAgentService.runAgentTurn(
        apiKey: _currentApiKey,
        userMessage: text,
        imageBytes: attachedImage,
        imageMimeType: attachedMime,
        conversationHistory: _apiHistory,
        articlePool: _articlePool,
        getBookmarks: () => widget.bookmarkedNews,
        isBookmarked: widget.isBookmarked,
        onSaveBookmark: widget.onToggleBookmark,
      );

      if (!mounted) return;
      setState(() {
        _messages.add(_AgentChatMessage(
          isUser: false,
          text: result.replyText,
          toolLogs: result.toolLogs,
          articles: result.referencedArticles,
        ));
        _isRunning = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_AgentChatMessage(
          isUser: false,
          text: '에이전트 실행 오류: ${e.toString().replaceFirst('Exception: ', '')}',
          isError: true,
        ));
        _isRunning = false;
      });
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = CupertinoColors.systemBackground.resolveFrom(context);
    final groupedBgColor =
    CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryLabelColor =
    CupertinoColors.secondaryLabel.resolveFrom(context);

    final bool canSend = !_isRunning &&
        (_inputController.text.trim().isNotEmpty || _pendingImageBytes != null);

    return CupertinoPageScaffold(
      backgroundColor: groupedBgColor,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bgColor,
        middle: const Text('AI 팩트체크 에이전트'),
        trailing: _messages.isNotEmpty
            ? CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _resetSession,
          child: const Text('초기화', style: TextStyle(fontSize: 14)),
        )
            : null,
      ),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _messages.isEmpty
                  ? _buildEmptyWelcome(
                  bgColor, labelColor, secondaryLabelColor)
                  : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                itemCount: _messages.length + (_isRunning ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_isRunning && index == _messages.length) {
                    return _buildThinkingBubble(
                        bgColor, secondaryLabelColor);
                  }
                  return _buildMessageItem(
                    _messages[index],
                    bgColor,
                    groupedBgColor,
                    labelColor,
                    secondaryLabelColor,
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: BoxDecoration(
                color: bgColor,
                border: Border(
                  top: BorderSide(
                    color: CupertinoColors.systemGrey5.resolveFrom(context),
                    width: 0.8,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_pendingImageBytes != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              _pendingImageBytes!,
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: -6,
                            right: -6,
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _pendingImageBytes = null;
                                _pendingImageMime = null;
                              }),
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(
                                  color: CupertinoColors.darkBackgroundGray,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  CupertinoIcons.xmark,
                                  size: 12,
                                  color: CupertinoColors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minSize: 38,
                        onPressed: _isRunning ? null : _pickScreenshotImage,
                        child: Icon(
                          CupertinoIcons.photo_on_rectangle,
                          size: 24,
                          color: _pendingImageBytes != null
                              ? CupertinoColors.systemBlue
                              : secondaryLabelColor,
                        ),
                      ),
                      Expanded(
                        child: CupertinoTextField(
                          controller: _inputController,
                          placeholder: _pendingImageBytes != null
                              ? '질문 입력 또는 바로 전송해 팩트체크'
                              : '스크린샷 첨부 또는 질문 입력...',
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: groupedBgColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CupertinoButton(
                        padding: const EdgeInsets.all(10),
                        color: canSend
                            ? CupertinoColors.systemBlue
                            : CupertinoColors.systemGrey3,
                        borderRadius: BorderRadius.circular(20),
                        minSize: 40,
                        onPressed: canSend ? () => _sendMessage() : null,
                        child: const Icon(
                          CupertinoIcons.arrow_up,
                          size: 18,
                          color: CupertinoColors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyWelcome(
      Color cardBgColor, Color labelColor, Color secondaryLabelColor) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: CupertinoColors.systemBlue.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(CupertinoIcons.checkmark_shield_fill,
                        color: CupertinoColors.systemBlue, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '멀티모달 팩트체크 에이전트',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: labelColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'SNS·메신저에서 본 뉴스 캡처나 통계 이미지를 왼쪽 사진 버튼으로 첨부해 보세요. AI가 이미지 속 주장을 판독한 뒤 실제 언론 보도와 대조해 사실 여부를 검증합니다.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: secondaryLabelColor,
                ),
              ),
              const SizedBox(height: 14),
              CupertinoButton(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                color: CupertinoColors.systemBlue.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                onPressed: _pickScreenshotImage,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(CupertinoIcons.photo_on_rectangle,
                        size: 18, color: CupertinoColors.systemBlue),
                    SizedBox(width: 8),
                    Text(
                      '갤러리에서 캡처 이미지 선택해 팩트체크',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: CupertinoColors.systemBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          '추천 텍스트 명령',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: secondaryLabelColor,
          ),
        ),
        const SizedBox(height: 10),
        ..._quickPrompts.map((prompt) {
          return GestureDetector(
            onTap: () => _sendMessage(prompt),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: CupertinoColors.systemBlue.withOpacity(0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(CupertinoIcons.bolt_fill,
                      size: 16, color: CupertinoColors.systemBlue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      prompt,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: labelColor,
                      ),
                    ),
                  ),
                  Icon(CupertinoIcons.chevron_right,
                      size: 15, color: secondaryLabelColor),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildThinkingBubble(Color cardBgColor, Color secondaryLabelColor) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: cardBgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CupertinoActivityIndicator(),
            const SizedBox(width: 10),
            Text(
              '이미지 판독 및 언론 보도 교차 검증 중...',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: secondaryLabelColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageItem(
      _AgentChatMessage msg,
      Color cardBgColor,
      Color groupedBgColor,
      Color labelColor,
      Color secondaryLabelColor,
      ) {
    if (msg.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CupertinoColors.systemBlue,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (msg.imageBytes != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    msg.imageBytes!,
                    width: 210,
                    fit: BoxFit.fitWidth,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                msg.text,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: CupertinoColors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBgColor,
          borderRadius: BorderRadius.circular(16),
          border: msg.isError
              ? Border.all(color: CupertinoColors.systemRed.withOpacity(0.4))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (msg.toolLogs.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: CupertinoColors.systemBlue.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '에이전트 검증 단계',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: CupertinoColors.systemBlue,
                      ),
                    ),
                    const SizedBox(height: 5),
                    ...msg.toolLogs.map((log) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        log,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: labelColor,
                        ),
                      ),
                    )),
                  ],
                ),
              ),
            ],
            Text(
              msg.text,
              style: TextStyle(
                fontSize: 15,
                height: 1.6,
                color: msg.isError ? CupertinoColors.systemRed : labelColor,
              ),
            ),
            if (msg.articles.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                '교차 검증에 활용된 기사 (${msg.articles.length}건 · 탭하여 원문 보기)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: secondaryLabelColor,
                ),
              ),
              const SizedBox(height: 8),
              ...msg.articles.map((item) {
                final article = item as Map;
                final bookmarked = widget.isBookmarked(article);
                return GestureDetector(
                  onTap: () => openNewsDetail(
                    context: context,
                    news: article,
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
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: groupedBgColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        NewsThumbnailBox(news: article, size: 46),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${article['category'] ?? '언론'} · ${article['timeAgo'] ?? '최신'}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: CupertinoColors.systemBlue,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                (article['title'] ?? '').toString(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: labelColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          bookmarked
                              ? CupertinoIcons.bookmark_fill
                              : CupertinoIcons.chevron_right,
                          size: 16,
                          color: bookmarked
                              ? CupertinoColors.systemBlue
                              : secondaryLabelColor,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}