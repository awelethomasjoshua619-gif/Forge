import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../models/transaction.dart';
import 'auth_provider.dart';

class WalletState {
  final double balance;
  final List<Transaction> transactions;
  final bool isLoading;
  final String? error;

  const WalletState({
    this.balance = 0.0,
    this.transactions = const [],
    this.isLoading = false,
    this.error,
  });

  WalletState copyWith({
    double? balance,
    List<Transaction>? transactions,
    bool? isLoading,
    String? error,
  }) => WalletState(
    balance: balance ?? this.balance,
    transactions: transactions ?? this.transactions,
    isLoading: isLoading ?? this.isLoading,
    error: error ?? this.error,
  );
}

class WalletNotifier extends Notifier<WalletState> {
  RealtimeChannel? _channel;

  @override
  WalletState build() {
    ref.watch(currentUserProvider); // Re-fetch on login/logout
    ref.onDispose(() => _channel?.unsubscribe());
    Future.microtask(() => _load());
    return const WalletState(isLoading: true);
  }

  bool _isMissingTableError(PostgrestException e) =>
      e.code == '42P01' ||
      e.code == 'PGRST205' ||
      e.code == '404' ||
      e.message.contains('PGRST205') ||
      e.message.contains('42P01') ||
      e.message.contains('Could not find the table');

  Future<void> _load() async {
    if (!SupabaseConfig.isInitialized) {
      state = state.copyWith(isLoading: false);
      return;
    }
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) {
      state = state.copyWith(isLoading: false);
      return;
    }

    try {
      state = state.copyWith(isLoading: true, error: null);

      double balance = 0.0;
      bool tablesExist = true;
      try {
        final walletData = await SupabaseConfig.client
            .from('wallets')
            .select()
            .eq('user_id', userId)
            .maybeSingle();

        balance = walletData != null
            ? (walletData['balance'] as num).toDouble()
            : 0.0;
      } on PostgrestException catch (e) {
        if (!_isMissingTableError(e)) rethrow;
        tablesExist = false;
      }

      List<Transaction> txns = [];
      try {
        final txData = await SupabaseConfig.client
            .from('transactions')
            .select()
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(50);

        txns = [for (final t in txData) Transaction.fromMap(t)];
      } on PostgrestException catch (e) {
        if (!_isMissingTableError(e)) rethrow;
        tablesExist = false;
      }

      state = state.copyWith(
        balance: balance,
        transactions: txns,
        isLoading: false,
      );

      if (tablesExist) {
        _subscribe(userId);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void _subscribe(String userId) {
    _channel = SupabaseConfig.client
        .channel('wallet:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'wallets',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            if (payload.newRecord.isNotEmpty) {
              state = state.copyWith(
                balance:
                    (payload.newRecord['balance'] as num?)?.toDouble() ??
                    state.balance,
              );
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'transactions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            if (payload.newRecord.isNotEmpty) {
              final tx = Transaction.fromMap(payload.newRecord);
              state = state.copyWith(
                transactions: [tx, ...state.transactions],
              );
            }
          },
        )
        .subscribe();
  }

  Future<void> sendMoney({
    required String toUserId,
    required double amount,
    String description = '',
  }) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) return;
    await SupabaseConfig.client.rpc('transfer_forge_coins', params: {
      'from_user': userId,
      'to_user': toUserId,
      'amount': amount,
      'description': description,
    });
    await _load();
  }

  Future<void> refresh() => _load();
}

final walletProvider = NotifierProvider<WalletNotifier, WalletState>(
  WalletNotifier.new,
);
