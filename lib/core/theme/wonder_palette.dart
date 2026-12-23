import 'package:flutter/material.dart';

class WonderTheme {
  const WonderTheme({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.palette,
  });

  final String id;
  final String title;
  final String subtitle;
  final WonderPalette palette;
}

class WonderPalette {
  const WonderPalette({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.bgTop,
    required this.bgBottom,
    required this.silhouette,
  });

  final Color primary;
  final Color secondary;
  final Color accent;
  final Color bgTop;
  final Color bgBottom;
  final String silhouette;

  factory WonderPalette.fromJson(Map<String, dynamic> json) {
    return WonderPalette(
      primary: _parseHex(json['primary'] as String),
      secondary: _parseHex(json['secondary'] as String),
      accent: _parseHex(json['accent'] as String),
      bgTop: _parseHex(json['bgTop'] as String),
      bgBottom: _parseHex(json['bgBottom'] as String),
      silhouette: json['silhouette'] as String? ?? 'mountains',
    );
  }

  static Color _parseHex(String hex) {
    final cleaned = hex.replaceAll('#', '');
    final value = int.parse(cleaned.length == 6 ? 'FF$cleaned' : cleaned, radix: 16);
    return Color(value);
  }

  static const WonderPalette defaultDaily = WonderPalette(
    primary: Color(0xFF3E5C76),
    secondary: Color(0xFF9AC2C9),
    accent: Color(0xFF1D2D44),
    bgTop: Color(0xFFBAD7DF),
    bgBottom: Color(0xFF284B63),
    silhouette: 'mountains',
  );

  static const int levelsPerChapter = 10;
  static const int campaignChapterCount = 10;
  static const int campaignLevelCount = levelsPerChapter * campaignChapterCount;

  /// Travel-inspired themes for the 10-chapter campaign (Levels 1–100).
  static const List<WonderTheme> chapters = [
    WonderTheme(
      id: 'sunlit_giza',
      title: 'Sunlit Giza',
      subtitle: 'Golden dunes & timeless stone',
      palette: WonderPalette(
        primary: Color(0xFFC97B36),
        secondary: Color(0xFFF2C17D),
        accent: Color(0xFF8B4513),
        bgTop: Color(0xFFF6D5A7),
        bgBottom: Color(0xFFB86B2B),
        silhouette: 'pyramids',
      ),
    ),
    WonderTheme(
      id: 'aegean_breeze',
      title: 'Aegean Breeze',
      subtitle: 'Whitewashed cliffs & cobalt sea',
      palette: WonderPalette(
        primary: Color(0xFF1E6F9F),
        secondary: Color(0xFF7BC8E2),
        accent: Color(0xFF0E3F60),
        bgTop: Color(0xFFA9DEF1),
        bgBottom: Color(0xFF1A5E8A),
        silhouette: 'domes',
      ),
    ),
    WonderTheme(
      id: 'kyoto_lantern',
      title: 'Kyoto Lantern',
      subtitle: 'Blossom paths & quiet shrines',
      palette: WonderPalette(
        primary: Color(0xFF8D4E6E),
        secondary: Color(0xFFF2B6C6),
        accent: Color(0xFF4A2545),
        bgTop: Color(0xFFF6CBD7),
        bgBottom: Color(0xFF62375B),
        silhouette: 'pagoda',
      ),
    ),
    WonderTheme(
      id: 'alpine_crest',
      title: 'Alpine Crest',
      subtitle: 'Crisp summits & glacier pines',
      palette: WonderPalette(
        primary: Color(0xFF2A7B76),
        secondary: Color(0xFF8FD3CC),
        accent: Color(0xFF164244),
        bgTop: Color(0xFFB8E7E1),
        bgBottom: Color(0xFF1D5959),
        silhouette: 'mountains',
      ),
    ),
    WonderTheme(
      id: 'emerald_canopy',
      title: 'Emerald Canopy',
      subtitle: 'Misty trails & sunlit ferns',
      palette: WonderPalette(
        primary: Color(0xFF2E7D4F),
        secondary: Color(0xFF9AD9AE),
        accent: Color(0xFF17452B),
        bgTop: Color(0xFFC6EED2),
        bgBottom: Color(0xFF1E5736),
        silhouette: 'mountains',
      ),
    ),
    WonderTheme(
      id: 'amber_canyon',
      title: 'Amber Canyon',
      subtitle: 'Red cliffs & warm desert wind',
      palette: WonderPalette(
        primary: Color(0xFFBA5A3A),
        secondary: Color(0xFFF3B291),
        accent: Color(0xFF742F19),
        bgTop: Color(0xFFF7CEB8),
        bgBottom: Color(0xFF8F3E23),
        silhouette: 'pyramids',
      ),
    ),
    WonderTheme(
      id: 'venice_twilight',
      title: 'Venice Twilight',
      subtitle: 'Quiet canals & glowing dusk',
      palette: WonderPalette(
        primary: Color(0xFF5D5C9A),
        secondary: Color(0xFFB9B8E6),
        accent: Color(0xFF2F2E60),
        bgTop: Color(0xFFD5D4F2),
        bgBottom: Color(0xFF3F3D75),
        silhouette: 'domes',
      ),
    ),
    WonderTheme(
      id: 'sahara_starlight',
      title: 'Sahara Starlight',
      subtitle: 'Quiet oasis & endless night sky',
      palette: WonderPalette(
        primary: Color(0xFF34548A),
        secondary: Color(0xFF9CB6DF),
        accent: Color(0xFF192B4D),
        bgTop: Color(0xFFC0D2EC),
        bgBottom: Color(0xFF213863),
        silhouette: 'pyramids',
      ),
    ),
    WonderTheme(
      id: 'nordic_aurora',
      title: 'Nordic Aurora',
      subtitle: 'Frosted fjords & dancing lights',
      palette: WonderPalette(
        primary: Color(0xFF1B7A7A),
        secondary: Color(0xFF7EE0D2),
        accent: Color(0xFF0E3E4C),
        bgTop: Color(0xFFA8ECE2),
        bgBottom: Color(0xFF124D5C),
        silhouette: 'mountains',
      ),
    ),
    WonderTheme(
      id: 'ivory_citadel',
      title: 'Ivory Citadel',
      subtitle: 'Marble arches & golden horizon',
      palette: WonderPalette(
        primary: Color(0xFFA8833B),
        secondary: Color(0xFFECD397),
        accent: Color(0xFF5D4418),
        bgTop: Color(0xFFF5E6C1),
        bgBottom: Color(0xFF7B5C24),
        silhouette: 'domes',
      ),
    ),
  ];

  /// Dedicated theme for Endless Horizon (Level 101+).
  static const WonderTheme endlessTheme = WonderTheme(
    id: 'endless_horizon',
    title: 'Endless Horizon',
    subtitle: 'Beyond Level 100 • Your freedom',
    palette: WonderPalette(
      primary: Color(0xFF1F5D6B),
      secondary: Color(0xFF88CCD6),
      accent: Color(0xFF0D2D36),
      bgTop: Color(0xFFBCE3E8),
      bgBottom: Color(0xFF103744),
      silhouette: 'mountains',
    ),
  );

  static WonderTheme themeForLevel(int levelNumber) {
    final lv = levelNumber < 1 ? 1 : levelNumber;
    if (lv > campaignLevelCount) return endlessTheme;
    final chapterIdx = (lv - 1) ~/ levelsPerChapter;
    return chapters[chapterIdx];
  }
}
