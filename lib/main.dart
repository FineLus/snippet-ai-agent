import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'screens/agent_screen.dart';
import 'screens/bookmark_settings_screen.dart';
import 'screens/home_search_screen.dart';
import 'services/storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NewsReaderApp());
}

// 앱 전체 테마, 로그인, 별명, API 키, 표시 설정 관리
class NewsReaderApp extends StatefulWidget {
  const NewsReaderApp({super.key});

  @override
  State<NewsReaderApp> createState() => _NewsReaderAppState();
}

class _NewsReaderAppState extends State<NewsReaderApp> {
  bool _isDarkMode = false;
  bool _isGuestMode = false;
  bool _isSigningIn = false;
  bool _showAiSettings = true;
  bool _showNotificationTest = true;
  String? _authErrorMessage;
  String _geminiApiKey = '';
  String _nickname = '';

  final GoogleSignIn _googleSignIn =
  GoogleSignIn(scopes: ['email', 'profile']);
  GoogleSignInAccount? _currentUser;

  @override
  void initState() {
    super.initState();
    _loadSavedPreferences();
    _googleSignIn.onCurrentUserChanged.listen((GoogleSignInAccount? account) {
      if (mounted) {
        setState(() {
          _currentUser = account;
          if (account != null) _isGuestMode = false;
        });
      }
    });
    _googleSignIn.signInSilently();
  }

  Future<void> _loadSavedPreferences() async {
    final savedDark = await LocalStorageService.loadDarkMode();
    final savedKey = await LocalStorageService.loadApiKey();
    final savedNickname = await LocalStorageService.loadNickname();
    final savedShowAi = await LocalStorageService.loadShowAiSettings();
    final savedShowNotiTest =
    await LocalStorageService.loadShowNotificationTest();
    if (mounted) {
      setState(() {
        _isDarkMode = savedDark;
        _geminiApiKey = savedKey;
        _nickname = savedNickname;
        _showAiSettings = savedShowAi;
        _showNotificationTest = savedShowNotiTest;
      });
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isSigningIn = true;
      _authErrorMessage = null;
    });

    try {
      final account = await _googleSignIn.signIn();
      if (mounted) {
        setState(() {
          _currentUser = account;
          _isSigningIn = false;
          if (account != null) _isGuestMode = false;
        });
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
          _authErrorMessage = (e.code == 'sign_in_canceled')
              ? null
              : '구글 로그인 실패 (${e.code}): Google Cloud 콘솔에 패키지명과 SHA-1 인증서가 등록되어 있는지 확인해 주세요.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
          _authErrorMessage = '로그인 중 오류가 발생했습니다: $e';
        });
      }
    }
  }

  Future<void> _handleGoogleSignOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _currentUser = null;
        _isGuestMode = false;
        _authErrorMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAuthenticated = _currentUser != null || _isGuestMode;

    return CupertinoApp(
      title: '스니펫',
      theme: CupertinoThemeData(
        brightness: _isDarkMode ? Brightness.dark : Brightness.light,
        primaryColor: CupertinoColors.systemBlue,
        scaffoldBackgroundColor: CupertinoColors.systemGroupedBackground,
      ),
      home: isAuthenticated
          ? MainTabScreen(
        isDarkMode: _isDarkMode,
        onThemeChanged: (v) {
          setState(() => _isDarkMode = v);
          LocalStorageService.saveDarkMode(v);
        },
        currentUser: _currentUser,
        nickname: _nickname,
        onNicknameChanged: (v) {
          final trimmed = v.trim();
          setState(() => _nickname = trimmed);
          LocalStorageService.saveNickname(trimmed);
        },
        showAiSettings: _showAiSettings,
        onShowAiSettingsChanged: (v) {
          setState(() => _showAiSettings = v);
          LocalStorageService.saveShowAiSettings(v);
        },
        showNotificationTest: _showNotificationTest,
        onShowNotificationTestChanged: (v) {
          setState(() => _showNotificationTest = v);
          LocalStorageService.saveShowNotificationTest(v);
        },
        onSignIn: _handleGoogleSignIn,
        onSignOut: _handleGoogleSignOut,
        onGoToLoginScreen: () => setState(() {
          _isGuestMode = false;
          _authErrorMessage = null;
        }),
        apiKey: _geminiApiKey,
        onApiKeyChanged: (v) {
          final trimmed = v.trim();
          setState(() => _geminiApiKey = trimmed);
          LocalStorageService.saveApiKey(trimmed);
        },
      )
          : LoginPage(
        isSigningIn: _isSigningIn,
        errorMessage: _authErrorMessage,
        onGoogleSignIn: _handleGoogleSignIn,
        onContinueAsGuest: () => setState(() {
          _isGuestMode = true;
          _authErrorMessage = null;
        }),
      ),
    );
  }
}

// 첫 화면 (Google 로그인 / 둘러보기)
class LoginPage extends StatelessWidget {
  final bool isSigningIn;
  final String? errorMessage;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onContinueAsGuest;

  const LoginPage({
    super.key,
    required this.isSigningIn,
    required this.errorMessage,
    required this.onGoogleSignIn,
    required this.onContinueAsGuest,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = CupertinoColors.systemBackground.resolveFrom(context);
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryLabelColor =
    CupertinoColors.secondaryLabel.resolveFrom(context);
    final borderColor = CupertinoColors.systemGrey4.resolveFrom(context);

    return CupertinoPageScaffold(
      backgroundColor: bgColor,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: CupertinoColors.systemBlue.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(CupertinoIcons.news_solid,
                      size: 38, color: CupertinoColors.systemBlue),
                ),
              ),
              const SizedBox(height: 24),
              Text('스니펫',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.8,
                      color: labelColor)),
              const SizedBox(height: 10),
              Text(
                '주요 언론사 실시간 뉴스와 AI 논조 대조를\n한곳에서 깔끔하게 모아보세요.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15.5, height: 1.5, color: secondaryLabelColor),
              ),
              const Spacer(flex: 3),
              if (errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                      color: CupertinoColors.systemRed.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10)),
                  child: Text(errorMessage!,
                      style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: CupertinoColors.systemRed)),
                ),
              GestureDetector(
                onTap: isSigningIn ? null : onGoogleSignIn,
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                          color: CupertinoColors.black.withOpacity(0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 3)),
                    ],
                  ),
                  child: isSigningIn
                      ? const Center(child: CupertinoActivityIndicator())
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: CupertinoColors.systemBlue
                                .withOpacity(0.12),
                            shape: BoxShape.circle),
                        child: const Text('G',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: CupertinoColors.systemBlue)),
                      ),
                      const SizedBox(width: 12),
                      Text('Google 계정으로 계속하기',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: labelColor)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              CupertinoButton(
                onPressed: isSigningIn ? null : onContinueAsGuest,
                child: Text('로그인 없이 둘러보기',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: secondaryLabelColor)),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// 하단 4개 탭바(홈, AI 에이전트, 북마크, 설정) 및 활동 기록 동기화 화면
class MainTabScreen extends StatefulWidget {
  final bool isDarkMode;
  final Function(bool) onThemeChanged;
  final GoogleSignInAccount? currentUser;
  final String nickname;
  final Function(String) onNicknameChanged;
  final bool showAiSettings;
  final Function(bool) onShowAiSettingsChanged;
  final bool showNotificationTest;
  final Function(bool) onShowNotificationTestChanged;
  final Future<void> Function() onSignIn;
  final Future<void> Function() onSignOut;
  final VoidCallback onGoToLoginScreen;
  final String apiKey;
  final Function(String) onApiKeyChanged;

  const MainTabScreen({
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
    required this.onSignIn,
    required this.onSignOut,
    required this.onGoToLoginScreen,
    required this.apiKey,
    required this.onApiKeyChanged,
  });

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen> {
  final List _bookmarkedNews = [];
  final List _likedNews = [];
  final List _commentedNews = [];
  String? _latestTopHeadline;

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    final savedBookmarks = await LocalStorageService.loadBookmarks();
    final savedLiked = await LocalStorageService.loadLikedArticles();
    final savedCommented = await LocalStorageService.loadCommentedArticles();
    if (mounted) {
      setState(() {
        _bookmarkedNews
          ..clear()
          ..addAll(savedBookmarks);
        _likedNews
          ..clear()
          ..addAll(savedLiked);
        _commentedNews
          ..clear()
          ..addAll(savedCommented);
      });
    }
  }

  void _toggleBookmark(Map news) {
    final key = LocalStorageService.articleKey(news);
    setState(() {
      final exists = _bookmarkedNews
          .any((item) => LocalStorageService.articleKey(item as Map) == key);
      if (exists) {
        _bookmarkedNews.removeWhere(
                (item) => LocalStorageService.articleKey(item as Map) == key);
      } else {
        _bookmarkedNews.insert(0, Map.from(news));
      }
    });
    LocalStorageService.saveBookmarks(_bookmarkedNews);
  }

  bool _isBookmarked(Map news) {
    final key = LocalStorageService.articleKey(news);
    return _bookmarkedNews
        .any((item) => LocalStorageService.articleKey(item as Map) == key);
  }

  void _handleReactionChanged(Map news, String? reaction) {
    final key = LocalStorageService.articleKey(news);
    setState(() {
      _likedNews.removeWhere(
              (item) => LocalStorageService.articleKey(item as Map) == key);
      if (reaction == 'like') {
        final copy = Map.from(news);
        copy['color'] = CupertinoColors.systemIndigo;
        copy['icon'] = CupertinoIcons.hand_thumbsup_fill;
        _likedNews.insert(0, copy);
      }
    });
    LocalStorageService.saveLikedArticles(_likedNews);
  }

  void _handleCommentsChanged(Map news, List comments) {
    final key = LocalStorageService.articleKey(news);
    setState(() {
      _commentedNews.removeWhere(
              (item) => LocalStorageService.articleKey(item as Map) == key);
      if (comments.isNotEmpty) {
        final latest = comments.first as Map;
        final copy = Map.from(news);
        copy['userCommentPreview'] = (latest['content'] ?? '').toString();
        copy['userCommentTime'] = (latest['time'] ?? '').toString();
        copy['userCommentCount'] = comments.length;
        copy['color'] = CupertinoColors.systemTeal;
        copy['icon'] = CupertinoIcons.chat_bubble_2_fill;
        _commentedNews.insert(0, copy);
      }
    });
    LocalStorageService.saveCommentedArticles(_commentedNews);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoTabScaffold(
      tabBar: CupertinoTabBar(
        items: const [
          BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.news),
              activeIcon: Icon(CupertinoIcons.news_solid),
              label: '홈'),
          BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.sparkles),
              activeIcon: Icon(CupertinoIcons.sparkles),
              label: 'AI 에이전트'),
          BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.bookmark),
              activeIcon: Icon(CupertinoIcons.bookmark_fill),
              label: '북마크'),
          BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.settings),
              activeIcon: Icon(CupertinoIcons.settings_solid),
              label: '설정'),
        ],
      ),
      tabBuilder: (context, index) {
        switch (index) {
          case 0:
            return CupertinoTabView(
              builder: (context) => NewsHomePage(
                onToggleBookmark: _toggleBookmark,
                onBookmarksChanged: () =>
                    LocalStorageService.saveBookmarks(_bookmarkedNews),
                isBookmarked: _isBookmarked,
                onReactionChanged: _handleReactionChanged,
                onCommentsActivityChanged: _handleCommentsChanged,
                onTopHeadlineLoaded: (h) => _latestTopHeadline = h,
                currentUser: widget.currentUser,
                nickname: widget.nickname,
                onGoToLoginScreen: widget.onGoToLoginScreen,
                apiKey: widget.apiKey,
                onApiKeyChanged: widget.onApiKeyChanged,
              ),
            );
          case 1:
            return CupertinoTabView(
              builder: (context) => AgentChatPage(
                bookmarkedNews: _bookmarkedNews,
                isBookmarked: _isBookmarked,
                onToggleBookmark: _toggleBookmark,
                onBookmarksChanged: () =>
                    LocalStorageService.saveBookmarks(_bookmarkedNews),
                onReactionChanged: _handleReactionChanged,
                onCommentsActivityChanged: _handleCommentsChanged,
                currentUser: widget.currentUser,
                nickname: widget.nickname,
                onGoToLoginScreen: widget.onGoToLoginScreen,
                apiKey: widget.apiKey,
                onApiKeyChanged: widget.onApiKeyChanged,
              ),
            );
          case 2:
            return CupertinoTabView(
              builder: (context) => BookmarkPage(
                bookmarkedNews: _bookmarkedNews,
                likedNews: _likedNews,
                commentedNews: _commentedNews,
                onToggleBookmark: _toggleBookmark,
                onBookmarksChanged: () =>
                    LocalStorageService.saveBookmarks(_bookmarkedNews),
                onReactionChanged: _handleReactionChanged,
                onCommentsActivityChanged: _handleCommentsChanged,
                currentUser: widget.currentUser,
                nickname: widget.nickname,
                onGoToLoginScreen: widget.onGoToLoginScreen,
                apiKey: widget.apiKey,
                onApiKeyChanged: widget.onApiKeyChanged,
              ),
            );
          case 3:
          default:
            return CupertinoTabView(
              builder: (context) => SettingsPage(
                isDarkMode: widget.isDarkMode,
                onThemeChanged: widget.onThemeChanged,
                currentUser: widget.currentUser,
                nickname: widget.nickname,
                onNicknameChanged: widget.onNicknameChanged,
                showAiSettings: widget.showAiSettings,
                onShowAiSettingsChanged: widget.onShowAiSettingsChanged,
                showNotificationTest: widget.showNotificationTest,
                onShowNotificationTestChanged:
                widget.onShowNotificationTestChanged,
                sampleHeadline: _latestTopHeadline,
                onSignIn: widget.onSignIn,
                onSignOut: widget.onSignOut,
                onGoToLoginScreen: widget.onGoToLoginScreen,
                apiKey: widget.apiKey,
                onApiKeyChanged: widget.onApiKeyChanged,
              ),
            );
        }
      },
    );
  }
}