class SubmissionResult {
  final int id;
  final String status;
  final String? category;
  final double? confidence;
  final String? itemDescription;
  final String? reason;
  final int quantity;
  final int pointsAwarded;
  final String message;

  const SubmissionResult({
    required this.id,
    required this.status,
    this.category,
    this.confidence,
    this.itemDescription,
    this.reason,
    required this.quantity,
    required this.pointsAwarded,
    required this.message,
  });

  factory SubmissionResult.fromJson(Map<String, dynamic> j) => SubmissionResult(
        id: (j['id'] as num).toInt(),
        status: j['status'] as String,
        category: j['category'] as String?,
        confidence: (j['confidence'] as num?)?.toDouble(),
        itemDescription: j['itemDescription'] as String?,
        reason: j['reason'] as String?,
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        pointsAwarded: (j['pointsAwarded'] as num?)?.toInt() ?? 0,
        message: (j['message'] ?? '') as String,
      );

  bool get isApproved => status == 'auto_approved' || status == 'approved';
}