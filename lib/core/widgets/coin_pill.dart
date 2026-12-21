import 'package:flutter/material.dart';
import 'package:wow_clone/core/theme/app_theme.dart';

class CoinPill extends StatelessWidget {
  const CoinPill({
    super.key,
    required this.coins,
    this.onTap,
    this.compact = false,
  });

  final int coins;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(24),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 5 : 7,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: compact ? 18 : 22,
                height: compact ? 18 : 22,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFFFFDE6B), AppTheme.coinGold],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x44B87B0A),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.star_rounded,
                  size: compact ? 12 : 14,
                  color: AppTheme.coinGoldDark,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$coins',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: compact ? 13 : 15,
                  color: AppTheme.inkDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
