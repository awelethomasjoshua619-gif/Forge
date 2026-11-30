import 'package:flutter/material.dart';

enum BrotherhoodRank {
  recruit(
    id: 'recruit',
    title: 'Recruit',
    code: 'RECRUIT',
    minXp: 0,
    nextXp: 100,
    svgAsset: 'assets/icons/shield.svg',
    iconFallback: Icons.shield_outlined,
  ),
  brother(
    id: 'brother',
    title: 'Brother',
    code: 'BROTHER',
    minXp: 100,
    nextXp: 500,
    svgAsset: 'assets/icons/swords.svg',
    iconFallback: Icons.military_tech_outlined,
  ),
  veteran(
    id: 'veteran',
    title: 'Veteran',
    code: 'VETERAN',
    minXp: 500,
    nextXp: 1500,
    svgAsset: 'assets/icons/fist.svg',
    iconFallback: Icons.workspace_premium_outlined,
  ),
  elder(
    id: 'elder',
    title: 'Elder',
    code: 'ELDER',
    minXp: 1500,
    nextXp: 1500,
    svgAsset: 'assets/icons/crown.svg',
    iconFallback: Icons.military_tech_rounded,
  );

  final String id;
  final String title;
  final String code;
  final int minXp;
  final int nextXp;
  final String svgAsset;
  final IconData iconFallback;

  const BrotherhoodRank({
    required this.id,
    required this.title,
    required this.code,
    required this.minXp,
    required this.nextXp,
    required this.svgAsset,
    required this.iconFallback,
  });

  static BrotherhoodRank fromTierOrXp(String? tier, [int xp = 0]) {
    if (tier != null) {
      final normalized = tier.toLowerCase().trim();
      for (final r in BrotherhoodRank.values) {
        if (r.id == normalized) return r;
      }
    }
    // Calculate by XP if tier is unset or default
    if (xp >= 1500) return BrotherhoodRank.elder;
    if (xp >= 500) return BrotherhoodRank.veteran;
    if (xp >= 100) return BrotherhoodRank.brother;
    return BrotherhoodRank.recruit;
  }

  BrotherhoodRank? get nextRank {
    switch (this) {
      case BrotherhoodRank.recruit:
        return BrotherhoodRank.brother;
      case BrotherhoodRank.brother:
        return BrotherhoodRank.veteran;
      case BrotherhoodRank.veteran:
        return BrotherhoodRank.elder;
      case BrotherhoodRank.elder:
        return null; // Top tier
    }
  }

  double progressInRank(int currentXp) {
    if (this == BrotherhoodRank.elder) return 1.0;
    final range = nextXp - minXp;
    if (range <= 0) return 1.0;
    final progress = (currentXp - minXp) / range;
    return progress.clamp(0.0, 1.0);
  }
}
