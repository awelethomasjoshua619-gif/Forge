class Challenge {
  final String id;
  final String tag; // 'Weekly' | 'Daily'
  final String title;
  final String subtitle;
  final double progress; // 0.0 to 1.0
  final int currentCount;
  final int targetCount;
  final List<String> participantUrls;
  final int extraParticipants;

  const Challenge({
    required this.id,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.currentCount,
    required this.targetCount,
    required this.participantUrls,
    required this.extraParticipants,
  });

  factory Challenge.fromMap(Map<String, dynamic> m, {String? currentUserId}) {
    final participants = (m['challenge_participants'] as List<dynamic>?) ?? [];
    int currentCount = 0;
    int targetCount = 100;

    if (currentUserId != null) {
      final userPart = participants.firstWhere(
        (p) => (p is Map ? p['user_id'] : null) == currentUserId,
        orElse: () => null,
      );
      if (userPart != null && userPart is Map) {
        currentCount = (userPart['progress'] as num?)?.toInt() ?? 0;
      }
    } else if (participants.isNotEmpty) {
      final firstPart = participants.first;
      if (firstPart is Map) {
        currentCount = (firstPart['progress'] as num?)?.toInt() ?? 0;
      }
    }

    if (m['current_count'] != null) {
      currentCount = (m['current_count'] as num).toInt();
    }

    if (m['target_count'] != null) {
      targetCount = (m['target_count'] as num).toInt();
    } else if (m['target'] != null) {
      targetCount = (m['target'] as num).toInt();
    }

    final double progress = targetCount > 0
        ? (currentCount / targetCount).clamp(0.0, 1.0)
        : ((m['progress'] as num?)?.toDouble() ?? 0.0);

    final participantUrls = <String>[];
    for (final p in participants) {
      if (p is Map && p['profiles'] != null && p['profiles']['avatar_url'] != null) {
        participantUrls.add(p['profiles']['avatar_url'] as String);
      }
    }

    final extra = participants.length > participantUrls.length
        ? participants.length - participantUrls.length
        : (m['extra_participants'] as int? ?? 0);

    return Challenge(
      id: m['id'] as String,
      tag: m['tag'] as String? ?? 'Daily',
      title: m['title'] as String? ?? 'Challenge',
      subtitle: m['description'] as String? ?? m['subtitle'] as String? ?? 'Brotherhood Goal',
      progress: progress,
      currentCount: currentCount,
      targetCount: targetCount,
      participantUrls: participantUrls.isNotEmpty
          ? participantUrls
          : (m['participant_urls'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      extraParticipants: extra,
    );
  }

  Challenge copyWith({
    String? id,
    String? tag,
    String? title,
    String? subtitle,
    double? progress,
    int? currentCount,
    int? targetCount,
    List<String>? participantUrls,
    int? extraParticipants,
  }) {
    return Challenge(
      id: id ?? this.id,
      tag: tag ?? this.tag,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      progress: progress ?? this.progress,
      currentCount: currentCount ?? this.currentCount,
      targetCount: targetCount ?? this.targetCount,
      participantUrls: participantUrls ?? this.participantUrls,
      extraParticipants: extraParticipants ?? this.extraParticipants,
    );
  }
}
