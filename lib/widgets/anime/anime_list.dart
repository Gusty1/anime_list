import 'package:material_ui/material_ui.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/widgets/anime/anime_card.dart';

// 動畫清單的放動畫卡片的ListView
class AnimeList extends StatelessWidget {
  final List<AnimeItem> animeList;

  /// 是否為收藏頁視圖，傳遞給 [AnimeCard] 控制日期前綴顯示。
  final bool isFavoriteView;

  const AnimeList({
    super.key,
    required this.animeList,
    this.isFavoriteView = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      // 沒有底部列的頁面會延伸到系統導航列下方，底部要多留導航列的高度
      padding: EdgeInsets.fromLTRB(
        8.0,
        4.0,
        8.0,
        4.0 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: animeList.length,
      itemBuilder: (context, index) {
        final item = animeList[index];
        // 動畫卡片
        return AnimeCard(
          key: ValueKey(item.key),
          animeItem: item,
          isFavoriteView: isFavoriteView,
        );
      },
    );
  }
}
