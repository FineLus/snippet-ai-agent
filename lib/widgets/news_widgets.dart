import 'package:flutter/cupertino.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../screens/detail_screen.dart';

// 실제 취재 사진 썸네일 위젯
class NewsThumbnailBox extends StatelessWidget {
  final Map news;
  final double size;

  const NewsThumbnailBox({
    super.key,
    required this.news,
    this.size = 68,
  });

  @override
  Widget build(BuildContext context) {
    final String? imageUrl = news['imageUrl'];
    final Color thumbColor = news['color'] ?? CupertinoColors.systemBlue;
    final IconData thumbIcon = news['icon'] ?? CupertinoIcons.news_solid;

    final Widget fallbackBox = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: thumbColor.withOpacity(0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        thumbIcon,
        color: thumbColor,
        size: size * 0.4,
      ),
    );

    if (imageUrl == null || imageUrl.isEmpty) {
      return fallbackBox;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.network(
          imageUrl,
          fit: BoxFit.cover,
          headers: const {'User-Agent': 'Mozilla/5.0'},
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              width: size,
              height: size,
              color: CupertinoColors.systemGrey6.resolveFrom(context),
              child: const Center(
                child: CupertinoActivityIndicator(radius: 8),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) => fallbackBox,
        ),
      ),
    );
  }
}

// 공통 기사 상세 화면 이동 헬퍼
void openNewsDetail({
  required BuildContext context,
  required Map news,
  required bool Function(Map) isBookmarked,
  required Function(Map) onToggleBookmark,
  required VoidCallback onBookmarksChanged,
  required Function(Map, String?) onReactionChanged,
  required Function(Map, List) onCommentsActivityChanged,
  required GoogleSignInAccount? currentUser,
  required String nickname,
  required VoidCallback onGoToLoginScreen,
  required String apiKey,
  required Function(String) onApiKeyChanged,
  VoidCallback? onReturn,
}) {
  Navigator.of(context)
      .push(
    CupertinoPageRoute(
      builder: (context) => NewsDetailPage(
        news: news,
        isBookmarked: isBookmarked(news),
        onToggleBookmark: () => onToggleBookmark(news),
        onBookmarksChanged: onBookmarksChanged,
        onReactionChanged: onReactionChanged,
        onCommentsActivityChanged: onCommentsActivityChanged,
        isArticleBookmarked: isBookmarked,
        onToggleAnyBookmark: onToggleBookmark,
        currentUser: currentUser,
        nickname: nickname,
        onGoToLoginScreen: onGoToLoginScreen,
        apiKey: apiKey,
        onApiKeyChanged: onApiKeyChanged,
      ),
    ),
  )
      .then((_) {
    if (onReturn != null) onReturn();
  });
}