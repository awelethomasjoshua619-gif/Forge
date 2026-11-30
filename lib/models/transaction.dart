class Transaction {
  final String id;
  final String userId;
  final String type; // 'credit' | 'debit' | 'tip' | 'reward'
  final double amount;
  final String description;
  final String status; // 'pending' | 'completed' | 'failed'
  final DateTime createdAt;

  const Transaction({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  factory Transaction.fromMap(Map<String, dynamic> m) => Transaction(
    id: m['id'] as String,
    userId: m['user_id'] as String,
    type: m['type'] as String,
    amount: (m['amount'] as num).toDouble(),
    description: m['description'] as String? ?? '',
    status: m['status'] as String? ?? 'completed',
    createdAt: DateTime.parse(m['created_at'] as String),
  );

  bool get isCredit =>
      type == 'credit' || type == 'reward' || type == 'tip_received';
}
