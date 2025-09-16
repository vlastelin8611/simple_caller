import 'package:flutter/material.dart';

class UserAvatar extends StatelessWidget {
  final String name;
  final double size;
  final Color? backgroundColor;
  final Color? textColor;
  final String? imageUrl;

  const UserAvatar({
    super.key,
    required this.name,
    this.size = 40.0,
    this.backgroundColor,
    this.textColor,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: size / 2,
        backgroundImage: NetworkImage(imageUrl!),
        onBackgroundImageError: (_, __) => {},
        child: _buildInitials(context),
      );
    }

    return CircleAvatar(
      radius: size / 2,
      backgroundColor: backgroundColor ?? _getBackgroundColor(name),
      child: _buildInitials(context),
    );
  }

  Widget _buildInitials(BuildContext context) {
    final initials = _getInitials(name);
    return Text(
      initials,
      style: TextStyle(
        color: textColor ?? Colors.white,
        fontSize: (size * 0.4).clamp(12.0, 24.0),
        fontWeight: FontWeight.w600,
      ),
    );
  }

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    
    final words = name.trim().split(' ');
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    } else {
      return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
    }
  }

  Color _getBackgroundColor(String name) {
    // Generate consistent color based on name
    final colors = [
      const Color(0xFF1976D2), // Blue
      const Color(0xFF388E3C), // Green  
      const Color(0xFFE64A19), // Orange
      const Color(0xFF7B1FA2), // Purple
      const Color(0xFFD32F2F), // Red
      const Color(0xFF0097A7), // Teal
      const Color(0xFF5D4037), // Brown
      const Color(0xFF455A64), // Blue Grey
      const Color(0xFF00796B), // Dark Teal
      const Color(0xFF8E24AA), // Purple
      const Color(0xFFAF52BF), // Light Purple
      const Color(0xFF00ACC1), // Cyan
    ];

    final hash = name.toLowerCase().codeUnits.fold<int>(
      0, 
      (prev, codeUnit) => prev + codeUnit,
    );

    return colors[hash % colors.length];
  }
}
