class SubmissionResult {
  final int id;
  final String status;
  final String? category;
  final double? confidence;
  final String? itemDescription;
  final String? reason;
  final int quantity;
  final int pointsAwarded;
  final int pointsHeld; // automatic approval: given when a branch confirms the drop-off
  final String? dropOffBy; // last day to drop off (yyyy-mm-dd)
  final bool canSchedule;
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
    this.pointsHeld = 0,
    this.dropOffBy,
    this.canSchedule = false,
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
        pointsHeld: (j['pointsHeld'] as num?)?.toInt() ?? 0,
        dropOffBy: j['dropOffBy'] as String?,
        canSchedule: j['canSchedule'] == true,
        message: (j['message'] ?? '') as String,
      );

  bool get isApproved => status == 'auto_approved' || status == 'approved';
}