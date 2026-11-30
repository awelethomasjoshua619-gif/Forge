import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../core/theme/forge_theme.dart';
import '../models/upcoming_event.dart';
import '../services/brotherhood_realtime_service.dart';
import '../services/haptic_service.dart';
import '../widgets/avatar_widget.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  String _selectedCategory = 'All';

  final List<String> _categories = const [
    'All',
    'Mentorship',
    'Meetup',
    'Live Audio',
  ];

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(brotherhoodEventsProvider);

    return Scaffold(
      backgroundColor: ForgeTheme.background,
      appBar: AppBar(
        backgroundColor: ForgeTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: ForgeTheme.textPrimary, size: 18),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'BROTHERHOOD EVENTS',
          style: ForgeTheme.brandFont(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: ForgeTheme.textPrimary,
            letterSpacing: 1.1,
          ),
        ),
      ),
      body: Column(
        children: [
          // Category Filter Chips
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategory == cat;
                return GestureDetector(
                  onTap: () {
                    HapticService.selection();
                    setState(() => _selectedCategory = cat);
                  },
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : ForgeTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? Colors.white : ForgeTheme.border,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(
                          color: isSelected ? Colors.white : ForgeTheme.textSecondary,
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(color: ForgeTheme.border, height: 1),

          // Events List
          Expanded(
            child: eventsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
              error: (err, _) => Center(
                child: Text('Unable to load events', style: TextStyle(color: ForgeTheme.textMuted)),
              ),
              data: (events) {
                final filtered = _selectedCategory == 'All'
                    ? events
                    : events.where((e) => e.category.toLowerCase().contains(_selectedCategory.toLowerCase())).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.event_busy_outlined, size: 48, color: ForgeTheme.textMuted),
                        SizedBox(height: 12),
                        Text(
                          'No scheduled events in this category',
                          style: TextStyle(color: ForgeTheme.textPrimary, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final event = filtered[index];
                    return _EventCard(
                      event: event,
                      onToggleRSVP: () async {
                        HapticService.medium();
                        await BrotherhoodRealtimeService.instance.toggleJoinEvent(event.id);
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final UpcomingEvent event;
  final VoidCallback onToggleRSVP;

  const _EventCard({
    required this.event,
    required this.onToggleRSVP,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('EEE, MMM d');
    final formattedDate = dateFormat.format(event.date);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ForgeTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: event.isJoined ? Colors.white : ForgeTheme.border,
          width: event.isJoined ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarWidget(
                name: event.mentorName,
                avatarUrl: event.mentorAvatar,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                        color: ForgeTheme.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Host: ${event.mentorName}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 14, color: ForgeTheme.textMuted),
              const SizedBox(width: 6),
              Text(
                formattedDate,
                style: const TextStyle(color: ForgeTheme.textSecondary, fontSize: 13),
              ),
              const SizedBox(width: 14),
              const Icon(Icons.access_time_rounded, size: 14, color: ForgeTheme.textMuted),
              const SizedBox(width: 6),
              Text(
                event.timeRange,
                style: const TextStyle(color: ForgeTheme.textSecondary, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ForgeTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ForgeTheme.border),
                ),
                child: Text(
                  event.category,
                  style: const TextStyle(
                    color: ForgeTheme.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: onToggleRSVP,
                style: ElevatedButton.styleFrom(
                  backgroundColor: event.isJoined ? ForgeTheme.surface : Colors.white,
                  foregroundColor: event.isJoined ? Colors.white : Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: Colors.white,
                    ),
                  ),
                ),
                child: Text(
                  event.isJoined ? 'Joined (RSVP)' : 'RSVP Now',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

