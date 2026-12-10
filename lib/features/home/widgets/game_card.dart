import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../provider/home_provider.dart';
import 'home_style.dart';

class GameCard extends StatelessWidget {
  final GameItem game;
  final VoidCallback? onTap;

  const GameCard({super.key, required this.game, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 116,
      decoration: HomeStyle.card(r: 18),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: HomeStyle.softShadow,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: game.iconAsset.isNotEmpty
                        ? Image.asset(game.iconAsset, width: 58, height: 58, fit: BoxFit.cover)
                        : Container(
                      width: 58,
                      height: 58,
                      color: AppColors.hairline,
                      child: const Icon(Icons.videogame_asset, color: Colors.white54),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  game.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(color: AppColors.green, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${game.activePlayers} playing',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}