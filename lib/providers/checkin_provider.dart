import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/supabase/supabase_config.dart';
import '../services/haptic_service.dart';
import 'auth_provider.dart';

class DailyCheckinState {
  final bool isLockedIn;
  final bool trained;
  final bool learned;
  final bool disciplined;
  final int streak;
  final bool isLoading;

  const DailyCheckinState({
    this.isLockedIn = false,
    this.trained = false,
    this.learned = false,
    this.disciplined = false,
    this.streak = 0,
    this.isLoading = false,
  });

  DailyCheckinState copyWith({
    bool? isLockedIn,
    bool? trained,
    bool? learned,
    bool? disciplined,
    int? streak,
    bool? isLoading,
  }) => DailyCheckinState(
    isLockedIn: isLockedIn ?? this.isLockedIn,
    trained: trained ?? this.trained,
    learned: learned ?? this.learned,
    disciplined: disciplined ?? this.disciplined,
    streak: streak ?? this.streak,
    isLoading: isLoading ?? this.isLoading,
  );
}

class DailyCheckinNotifier extends StateNotifier<DailyCheckinState> {
  DailyCheckinNotifier() : super(const DailyCheckinState(isLoading: true)) {
    loadToday();
  }

  Future<void> loadToday() async {
    if (!SupabaseConfig.isInitialized) {
      state = state.copyWith(isLoading: false);
      return;
    }

    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) {
      state = state.copyWith(isLoading: false);
      return;
    }

    try {
      final todayStr = DateTime.now().toIso8601String().split('T').first;

      final checkin = await SupabaseConfig.client
          .from('daily_checkins')
          .select()
          .eq('user_id', userId)
          .eq('checkin_date', todayStr)
          .maybeSingle();

      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('streak')
          .eq('id', userId)
          .maybeSingle();

      final streak = (profile?['streak'] as int?) ?? 0;

      if (checkin != null) {
        state = DailyCheckinState(
          isLockedIn: true,
          trained: checkin['trained'] as bool? ?? false,
          learned: checkin['learned'] as bool? ?? false,
          disciplined: checkin['disciplined'] as bool? ?? false,
          streak: streak,
          isLoading: false,
        );
      } else {
        state = DailyCheckinState(
          isLockedIn: false,
          streak: streak,
          isLoading: false,
        );
      }
    } catch (e) {
      debugPrint('[CheckinNotifier] Error loading checkin: $e');
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> lockIn({
    required bool trained,
    required bool learned,
    required bool disciplined,
  }) async {
    HapticService.heavy();
    if (!SupabaseConfig.isInitialized) {
      state = state.copyWith(
        isLockedIn: true,
        trained: trained,
        learned: learned,
        disciplined: disciplined,
        streak: state.streak + 1,
      );
      HapticService.success();
      return true;
    }

    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return false;

    state = state.copyWith(isLoading: true);
    try {
      final todayStr = DateTime.now().toIso8601String().split('T').first;

      await SupabaseConfig.client.from('daily_checkins').insert({
        'user_id': userId,
        'checkin_date': todayStr,
        'trained': trained,
        'learned': learned,
        'disciplined': disciplined,
        'xp_earned': 25,
      });

      HapticService.success();

      state = DailyCheckinState(
        isLockedIn: true,
        trained: trained,
        learned: learned,
        disciplined: disciplined,
        streak: state.streak + 1,
        isLoading: false,
      );
      return true;
    } catch (e) {
      debugPrint('[CheckinNotifier] Failed to lock in: $e');
      state = state.copyWith(isLoading: false);
      return false;
    }
  }
}

final dailyCheckinProvider =
    StateNotifierProvider<DailyCheckinNotifier, DailyCheckinState>(
  (ref) {
    ref.watch(currentUserProvider);
    return DailyCheckinNotifier();
  },
);
