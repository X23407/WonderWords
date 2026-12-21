import 'package:flutter/material.dart';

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
}
