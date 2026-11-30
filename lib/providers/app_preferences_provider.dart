import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  final double textScale;
  final bool messageSounds;
  final bool notificationVibration;
  final bool achievementHaptics;
  final bool streakReminderSound;
  final int checkInHour;
  final int checkInMinute;
  final String mediaAutoDownload;

  const AppPreferences({
    this.textScale = 1.0,
    this.messageSounds = true,
    this.notificationVibration = true,
    this.achievementHaptics = true,
    this.streakReminderSound = true,
    this.checkInHour = 7,
    this.checkInMinute = 0,
    this.mediaAutoDownload = 'Wi-Fi only',
  });

  String get textScaleLabel {
    if (textScale <= 0.88) return 'Small';
    if (textScale >= 1.25) return 'Extra Large';
    if (textScale >= 1.12) return 'Large';
    return 'Default';
  }

  TimeOfDay get checkInTime => TimeOfDay(hour: checkInHour, minute: checkInMinute);

  AppPreferences copyWith({
    double? textScale,
    bool? messageSounds,
    bool? notificationVibration,
    bool? achievementHaptics,
    bool? streakReminderSound,
    int? checkInHour,
    int? checkInMinute,
    String? mediaAutoDownload,
  }) {
    return AppPreferences(
      textScale: textScale ?? this.textScale,
      messageSounds: messageSounds ?? this.messageSounds,
      notificationVibration: notificationVibration ?? this.notificationVibration,
      achievementHaptics: achievementHaptics ?? this.achievementHaptics,
      streakReminderSound: streakReminderSound ?? this.streakReminderSound,
      checkInHour: checkInHour ?? this.checkInHour,
      checkInMinute: checkInMinute ?? this.checkInMinute,
      mediaAutoDownload: mediaAutoDownload ?? this.mediaAutoDownload,
    );
  }
}

class AppPreferencesNotifier extends Notifier<AppPreferences> {
  static const _kTextScale = 'forge_pref_text_scale';
  static const _kMsgSounds = 'forge_pref_msg_sounds';
  static const _kNotifVib = 'forge_pref_notif_vib';
  static const _kAchHaptics = 'forge_pref_ach_haptics';
  static const _kStreakSound = 'forge_pref_streak_sound';
  static const _kCheckInHour = 'forge_pref_checkin_hour';
  static const _kCheckInMin = 'forge_pref_checkin_min';
  static const _kMediaDl = 'forge_pref_media_dl';

  @override
  AppPreferences build() {
    _load();
    return const AppPreferences();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = AppPreferences(
      textScale: prefs.getDouble(_kTextScale) ?? 1.0,
      messageSounds: prefs.getBool(_kMsgSounds) ?? true,
      notificationVibration: prefs.getBool(_kNotifVib) ?? true,
      achievementHaptics: prefs.getBool(_kAchHaptics) ?? true,
      streakReminderSound: prefs.getBool(_kStreakSound) ?? true,
      checkInHour: prefs.getInt(_kCheckInHour) ?? 7,
      checkInMinute: prefs.getInt(_kCheckInMin) ?? 0,
      mediaAutoDownload: prefs.getString(_kMediaDl) ?? 'Wi-Fi only',
    );
  }

  Future<void> setTextScale(double scale) async {
    state = state.copyWith(textScale: scale);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kTextScale, scale);
  }

  Future<void> setMessageSounds(bool val) async {
    state = state.copyWith(messageSounds: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kMsgSounds, val);
  }

  Future<void> setNotificationVibration(bool val) async {
    state = state.copyWith(notificationVibration: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotifVib, val);
  }

  Future<void> setAchievementHaptics(bool val) async {
    state = state.copyWith(achievementHaptics: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAchHaptics, val);
  }

  Future<void> setStreakReminderSound(bool val) async {
    state = state.copyWith(streakReminderSound: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kStreakSound, val);
  }

  Future<void> setCheckInTime(TimeOfDay time) async {
    state = state.copyWith(checkInHour: time.hour, checkInMinute: time.minute);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kCheckInHour, time.hour);
    await prefs.setInt(_kCheckInMin, time.minute);
  }

  Future<void> setMediaAutoDownload(String option) async {
    state = state.copyWith(mediaAutoDownload: option);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kMediaDl, option);
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferences>(
  AppPreferencesNotifier.new,
);
