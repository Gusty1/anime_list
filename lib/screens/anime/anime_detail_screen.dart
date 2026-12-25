import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_image_viewer/easy_image_viewer.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:anime_list/constants.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/widgets/app_loading_indicator.dart';
import 'package:anime_list/utils/logger.dart';
import 'package:anime_list/widgets/favorite/toggle_favorite.dart';
import 'package:anime_list/widgets/toast_utils.dart';
import 'package:anime_list/widgets/anime/image_save_utils.dart';

/// 動畫詳細資訊頁面
///
/// 頂部顯示 PV（沒有 PV 時為封面圖），全螢幕由 [YoutubePlayer] 自行處理。
class AnimeDetailScreen extends ConsumerStatefulWidget {
  final AnimeItem animeItem;

  const AnimeDetailScreen({super.key, required this.animeItem});

  @override
  ConsumerState<AnimeDetailScreen> createState() => _AnimeDetailScreenState();
}

class _AnimeDetailScreenState extends ConsumerState<AnimeDetailScreen> {
  /// 固定的作品資訊最多佔 PV／封面下方的高度比例
  static const double _maxInfoHeightRatio = 0.6;

  /// 平板橫放時 PV 會比畫面還高，限制高度才看得到下方的資訊
  static const double _maxPlayerHeightRatio = 0.5;

  bool _isSharing = false;

  /// PV 播放器控制器，僅在有 pv 且 videoId 有效時建立
  YoutubePlayerController? _ytController;

  StreamSubscription<YoutubePlayerValue>? _ytSubscription;

  @override
  void initState() {
    super.initState();
    _initYoutubeController();
  }

  @override
  void dispose() {
    _ytSubscription?.cancel();
    _ytController?.close();
    // 看全螢幕 PV 或封面時直接離開頁面（例如斷線），套件不會通知已關閉
    _restoreSystemUI();
    super.dispose();
  }

  void _onFullScreenChanged(bool isFullScreen) {
    if (!isFullScreen) _restoreSystemUI();
  }

  /// 離開全螢幕或封面後，還原系統列（時間列與導航鍵）與直向鎖定
  ///
  /// 套件只會切回 edgeToEdge 並開放所有方向；Android 9 以下會忽略 edgeToEdge，
  /// 因此要先明確顯示系統列。
  void _restoreSystemUI() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(appOrientations);
  }

  /// 初始化 YouTube 播放器控制器
  ///
  /// [YoutubePlayerController.convertUrlToId] 同時支援：
  ///   - https://www.youtube.com/watch?v=XCyj9KKKjUI
  ///   - https://youtu.be/1EeNEWgRKVE
  void _initYoutubeController() {
    if (!widget.animeItem.hasPv) return;

    final videoId = YoutubePlayerController.convertUrlToId(widget.animeItem.pv!);
    if (videoId == null) return;

    final controller = YoutubePlayerController.fromVideoId(
      videoId: videoId,
      params: const YoutubePlayerParams(enableCaption: false),
    );
    _ytController = controller;
    _ytSubscription = controller.listen((value) {
      if (value.playerState != PlayerState.ended) return;
      // 播完後重置到開頭並暫停，避免顯示 YouTube 推薦影片畫面
      controller.seekTo(seconds: 0, allowSeekAhead: true);
      controller.pauseVideo();
    });
  }

  /// 分享動漫詳細資訊（含圖片）
  Future<void> _shareAnimeDetails() async {
    if (!mounted || _isSharing) return;

    setState(() => _isSharing = true);

    final imageUrl = widget.animeItem.fullImageUrl;
    final shareText = [
      '${widget.animeItem.name} (${widget.animeItem.originalName})',
      '首播時間: ${widget.animeItem.date} ${widget.animeItem.time}',
      '${widget.animeItem.displayCarrier} / ${widget.animeItem.season}',
      if (widget.animeItem.official.isNotEmpty) '官方網站: ${widget.animeItem.official}',
      if (widget.animeItem.pv != null && widget.animeItem.pv!.isNotEmpty) 'PV: ${widget.animeItem.pv}',
      if (widget.animeItem.description.isNotEmpty) '\n${widget.animeItem.description}',
    ].where((line) => line.trim().isNotEmpty).join('\n');

    try {
      appLogger.d('正在從快取獲取圖片: $imageUrl');
      final file = await DefaultCacheManager().getSingleFile(imageUrl);
      final imageXFile = XFile(file.path, name: '${widget.animeItem.name}.png');
      await SharePlus.instance.share(ShareParams(files: [imageXFile], text: shareText));
    } catch (e, stackTrace) {
      appLogger.e('分享圖片時發生錯誤，將僅分享文字', error: e, stackTrace: stackTrace);
      if (mounted) {
        ToastUtils.showShortToastError(context, '圖片分享失敗，已改為分享文字');
      }
      await SharePlus.instance.share(ShareParams(text: shareText));
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  /// 開啟官方網站
  Future<void> _launchOfficialUrl() async {
    if (!mounted) return;
    try {
      await launchUrl(Uri.parse(widget.animeItem.official));
    } catch (e) {
      appLogger.e('無法開啟網址: ${widget.animeItem.official}', error: e);
      if (mounted) ToastUtils.showShortToastError(context, '無法開啟此網址');
    }
  }

  /// 使用 EasyImageViewer 全螢幕顯示封面圖
  void _showFullScreenImage(String imageUrl) {
    _ytController?.pauseVideo();
    showImageViewer(
      context,
      CachedNetworkImageProvider(imageUrl),
      doubleTapZoomable: true,
      swipeDismissible: true,
      onViewerDismissed: _restoreSystemUI,
    );
  }

  // ── AppBar ──────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar(ColorScheme colorScheme, bool isFavorite) {
    return AppBar(
      backgroundColor: colorScheme.inversePrimary,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
      centerTitle: true,
      title: Text(
        widget.animeItem.name,
        style: Theme.of(context).textTheme.titleLarge,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        IconButton(
          icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border, color: isFavorite ? colorScheme.error : null),
          tooltip: isFavorite ? '取消收藏' : '收藏動漫',
          onPressed: () => toggleFavorite(context, ref, widget.animeItem),
        ),
        IconButton(
          icon:
              _isSharing
                  ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: colorScheme.onSurface),
                  )
                  : const Icon(Icons.share_outlined),
          tooltip: '分享動漫資訊',
          onPressed: _isSharing ? null : _shareAnimeDetails,
        ),
      ],
    );
  }

  // ── Body ─────────────────────────────────────────────────────────────────

  /// 只有簡介會捲動；頂部的 [header]（PV 或封面圖）與作品資訊固定
  Widget _buildBody(Widget header, String imageUrl, ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(
          child: LayoutBuilder(
            builder:
                (context, constraints) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 小螢幕放大字級時資訊可能很高，超過上限就自行捲動，留空間給簡介
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: constraints.maxHeight * _maxInfoHeightRatio),
                      child: SingleChildScrollView(
                        primary: false,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                        child: _buildInfo(imageUrl, colorScheme, textTheme),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        // 內容延伸到系統導航列下方，底部要多留導航列的高度
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom),
                        child: Text(widget.animeItem.description, style: textTheme.bodyMedium?.copyWith(height: 1.5)),
                      ),
                    ),
                  ],
                ),
          ),
        ),
      ],
    );
  }

  /// 名稱、原名、封面按鈕與標籤
  Widget _buildInfo(String imageUrl, ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildNameTitle(colorScheme, textTheme),
        Text(
          widget.animeItem.originalName,
          style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 10),
        // 頂部是 PV 時，封面圖改由按鈕開啟
        if (_ytController != null) ...[
          _buildCoverImageRow(imageUrl, colorScheme, textTheme),
          const SizedBox(height: 10),
        ],
        _buildInfoChips(colorScheme, textTheme),
      ],
    );
  }

  // ── build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isFavorite = ref.watch(
      favoriteKeysProvider.select((keys) => keys.contains(widget.animeItem.key)),
    );
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final imageUrl = widget.animeItem.fullImageUrl;

    final ytController = _ytController;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: _buildAppBar(colorScheme, isFavorite),
      body: _buildBody(
        ytController == null ? _buildCoverImage(imageUrl, colorScheme) : _buildPlayer(ytController),
        imageUrl,
        colorScheme,
        textTheme,
      ),
    );
  }

  // ── Sub-widgets ──────────────────────────────────────────────────────────

  Widget _buildPlayer(YoutubePlayerController controller) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * _maxPlayerHeightRatio),
      child: Center(
        heightFactor: 1,
        child: YoutubePlayer(
          controller: controller,
          // 平板橫放時維持一般頁面，只有按下全螢幕鈕才放大
          autoFullScreen: false,
          onFullScreenChanged: _onFullScreenChanged,
        ),
      ),
    );
  }

  /// 查看封面按鈕列（按鈕 + 長按提示文字）
  Widget _buildCoverImageRow(String imageUrl, ColorScheme colorScheme, TextTheme textTheme) {
    return Wrap(
      spacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: () => _showFullScreenImage(imageUrl),
          onLongPress: () => handleImageLongPress(context, imageUrl, widget.animeItem.name),
          icon: Icon(Icons.image_outlined, size: 16, color: colorScheme.primary),
          label: Text('查看封面', style: textTheme.labelMedium?.copyWith(color: colorScheme.onSurface)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            side: BorderSide(color: colorScheme.outlineVariant),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        Text('長按可保存圖片', style: textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant)),
      ],
    );
  }

  /// 頂部封面圖區域（沒有 PV 時顯示）
  Widget _buildCoverImage(String imageUrl, ColorScheme colorScheme) {
    return GestureDetector(
      onTap: () => _showFullScreenImage(imageUrl),
      onLongPress: () => handleImageLongPress(context, imageUrl, widget.animeItem.name),
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            height: MediaQuery.of(context).size.height * 0.30,
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              memCacheWidth:
                  (MediaQuery.sizeOf(context).width *
                          MediaQuery.devicePixelRatioOf(context))
                      .round(),
              placeholder: (context, url) => const AppLoadingIndicator(),
              errorWidget:
                  (context, url, error) => Container(
                    color: colorScheme.surfaceContainerHighest,
                    child: Icon(Icons.broken_image_outlined, color: colorScheme.onSurfaceVariant, size: 48),
                  ),
            ),
          ),
          // 底部漸層遮罩
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, colorScheme.surface.withValues(alpha: 0.8)],
                ),
              ),
            ),
          ),
          // 右下角操作提示徽章
          Positioned(
            bottom: 8,
            right: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => handleImageLongPress(context, imageUrl, widget.animeItem.name),
                  child: _ImageHintBadge(icon: Icons.download_outlined, label: '儲存', colorScheme: colorScheme),
                ),
                const SizedBox(width: 6),
                _ImageHintBadge(icon: Icons.zoom_in, label: '放大', colorScheme: colorScheme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 複製動漫名稱至剪貼簿
  void _copyName() {
    Clipboard.setData(ClipboardData(text: widget.animeItem.name));
    ToastUtils.showShortToast(context, '複製成功');
  }

  /// 動漫名稱標題
  ///
  /// 有官方網站時顯示為可點擊超連結（底線），點擊開啟網址，長按複製名稱。
  /// 無官方網站時顯示為一般文字，長按複製名稱。
  Widget _buildNameTitle(ColorScheme colorScheme, TextTheme textTheme) {
    final hasOfficial = widget.animeItem.official.isNotEmpty;

    final nameText = Text(
      widget.animeItem.name,
      style: textTheme.bodyLarge?.copyWith(
        decoration: hasOfficial ? TextDecoration.underline : null,
        decorationColor: hasOfficial ? colorScheme.primary : null,
      ),
    );

    return InkWell(
      onTap: hasOfficial ? _launchOfficialUrl : null,
      onLongPress: _copyName,
      borderRadius: BorderRadius.circular(4),
      child: nameText,
    );
  }

  /// 資訊標籤列 (Chip)
  Widget _buildInfoChips(ColorScheme colorScheme, TextTheme textTheme) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _buildChip(Icons.calendar_today, '${widget.animeItem.date} ${widget.animeItem.time}', colorScheme, textTheme),
        _buildChip(Icons.tv, widget.animeItem.displayCarrier, colorScheme, textTheme),
        _buildChip(Icons.looks, '季度: ${widget.animeItem.season}', colorScheme, textTheme),
      ],
    );
  }

  /// 單一 Chip 標籤
  Widget _buildChip(IconData icon, String label, ColorScheme colorScheme, TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colorScheme.onSecondaryContainer),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: textTheme.labelSmall?.copyWith(color: colorScheme.onSecondaryContainer))),
        ],
      ),
    );
  }
}

/// 封面圖右下角的操作提示徽章（如「儲存」、「放大」）
class _ImageHintBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final ColorScheme colorScheme;

  const _ImageHintBadge({required this.icon, required this.label, required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorScheme.onSurface),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colorScheme.onSurface)),
        ],
      ),
    );
  }
}
