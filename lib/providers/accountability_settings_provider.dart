import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AccountabilitySettings {
  final String wingmanName;
  final bool wingmanRequired;
  final int stakeAmount; // 0, 5, 10, 25 in USD
  final bool offGridMode;
  final bool inactivityPing;
  final int vaultAutoDestructHours; // 0 (off), 24, 72
  final bool biometricLock;
  final bool decoyMode;

  const AccountabilitySettings({
    this.wingmanName = 'Not assigned',
    this.wingmanRequired = false,
    this.stakeAmount = 0,
    this.offGridMode = false,
    this.inactivityPing = true,
    this.vaultAutoDestructHours = 0,
    this.biometricLock = false,
    this.decoyMode = false,
  });

  AccountabilitySettings copyWith({
    String? wingmanName,
    bool? wingmanRequired,
    int? stakeAmount,
    bool? offGridMode,
    bool? inactivityPing,
    int? vaultAutoDestructHours,
    bool? biometricLock,
    bool? decoyMode,
  }) {
    return AccountabilitySettings(
      wingmanName: wingmanName ?? this.wingmanName,
      wingmanRequired: wingmanRequired ?? this.wingmanRequired,
      stakeAmount: stakeAmount ?? this.stakeAmount,
      offGridMode: offGridMode ?? this.offGridMode,
      inactivityPing: inactivityPing ?? this.inactivityPing,
      vaultAutoDestructHours:
          vaultAutoDestructHours ?? this.vaultAutoDestructHours,
      biometricLock: biometricLock ?? this.biometricLock,
      decoyMode: decoyMode ?? this.decoyMode,
    );
  }
}

class AccountabilitySettingsNotifier
    extends StateNotifier<AccountabilitySettings> {
  AccountabilitySettingsNotifier() : super(const AccountabilitySettings()) {
    _load();
  }

  static const _kPrefPrefix = 'forge_acc_';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = AccountabilitySettings(
      wingmanName:
          prefs.getString('${_kPrefPrefix}wingmanName') ?? 'Not assigned',
      wingmanRequired:
          prefs.getBool('${_kPrefPrefix}wingmanRequired') ?? false,
      stakeAmount: prefs.getInt('${_kPrefPrefix}stakeAmount') ?? 0,
      offGridMode: prefs.getBool('${_kPrefPrefix}offGridMode') ?? false,
      inactivityPing:
          prefs.getBool('${_kPrefPrefix}inactivityPing') ?? true,
      vaultAutoDestructHours:
          prefs.getInt('${_kPrefPrefix}vaultAutoDestructHours') ?? 0,
      biometricLock: prefs.getBool('${_kPrefPrefix}biometricLock') ?? false,
      decoyMode: prefs.getBool('${_kPrefPrefix}decoyMode') ?? false,
    );
  }

  Future<void> setWingman(String name) async {
    state = state.copyWith(wingmanName: name);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_kPrefPrefix}wingmanName', name);
  }

  Future<void> setWingmanRequired(bool val) async {
    state = state.copyWith(wingmanRequired: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_kPrefPrefix}wingmanRequired', val);
  }

  Future<void> setStakeAmount(int amount) async {
    state = state.copyWith(stakeAmount: amount);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_kPrefPrefix}stakeAmount', amount);
  }

  Future<void> setOffGridMode(bool val) async {
    state = state.copyWith(offGridMode: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_kPrefPrefix}offGridMode', val);
  }

  Future<void> setInactivityPing(bool val) async {
    state = state.copyWith(inactivityPing: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_kPrefPrefix}inactivityPing', val);
  }

  Future<void> setVaultAutoDestruct(int hours) async {
    state = state.copyWith(vaultAutoDestructHours: hours);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_kPrefPrefix}vaultAutoDestructHours', hours);
  }

  Future<void> setBiometricLock(bool val) async {
    state = state.copyWith(biometricLock: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_kPrefPrefix}biometricLock', val);
  }

  Future<void> setDecoyMode(bool val) async {
    state = state.copyWith(decoyMode: val);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_kPrefPrefix}decoyMode', val);
  }
}

final accountabilitySettingsProvider = StateNotifierProvider<
    AccountabilitySettingsNotifier, AccountabilitySettings>((ref) {
  return AccountabilitySettingsNotifier();
});
