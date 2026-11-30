class UpcomingEvent {
  final String id;
  final String title;
  final String mentorName;
  final String? mentorAvatar;
  final DateTime date;
  final String timeRange;
  final double rating;
  final String category;
  final bool isJoined;

  const UpcomingEvent({
    required this.id,
    required this.title,
    required this.mentorName,
    this.mentorAvatar,
    required this.date,
    required this.timeRange,
    this.rating = 5.0,
    this.category = 'Direct Mentorship',
    this.isJoined = false,
  });

  factory UpcomingEvent.fromMap(Map<String, dynamic> m, {String? currentUserId}) {
    final profile = m['profiles'] as Map<String, dynamic>?;
    final startsAt = m['starts_at'] != null
        ? DateTime.parse(m['starts_at'] as String)
        : (m['date'] != null ? DateTime.parse(m['date'].toString()) : DateTime.now());
    final endsAt = m['ends_at'] != null ? DateTime.parse(m['ends_at'] as String) : null;

    final attendees = (m['event_attendees'] as List<dynamic>?) ?? [];
    final isJoined = currentUserId != null &&
        attendees.any((a) => (a is Map ? a['user_id'] : a) == currentUserId);

    String formatTime(DateTime dt) {
      final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final period = dt.hour >= 12 ? 'PM' : 'AM';
      final min = dt.minute.toString().padLeft(2, '0');
      return '$hour:$min $period';
    }

    final timeRange = endsAt != null
        ? '${formatTime(startsAt)} - ${formatTime(endsAt)}'
        : formatTime(startsAt);

    return UpcomingEvent(
      id: m['id'] as String,
      title: m['title'] as String? ?? 'Brotherhood Meetup',
      mentorName: profile?['display_name'] ?? profile?['username'] ?? m['mentor_name'] ?? 'Brother Mentor',
      mentorAvatar: profile?['avatar_url'] as String? ?? m['mentor_avatar'] as String?,
      date: startsAt,
      timeRange: m['time_range'] as String? ?? timeRange,
      rating: (profile?['rating'] as num?)?.toDouble() ?? (m['rating'] as num?)?.toDouble() ?? 5.0,
      category: m['location_label'] as String? ?? m['category'] as String? ?? 'Direct Mentorship',
      isJoined: m['is_joined'] as bool? ?? isJoined,
    );
  }

  UpcomingEvent copyWith({
    String? id,
    String? title,
    String? mentorName,
    String? mentorAvatar,
    DateTime? date,
    String? timeRange,
    double? rating,
    String? category,
    bool? isJoined,
  }) {
    return UpcomingEvent(
      id: id ?? this.id,
      title: title ?? this.title,
      mentorName: mentorName ?? this.mentorName,
      mentorAvatar: mentorAvatar ?? this.mentorAvatar,
      date: date ?? this.date,
      timeRange: timeRange ?? this.timeRange,
      rating: rating ?? this.rating,
      category: category ?? this.category,
      isJoined: isJoined ?? this.isJoined,
    );
  }
}
