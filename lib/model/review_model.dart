class ReviewModel {
  final String requestId;
  final String customerId;
  final String technicianId;
  final int stars;
  final List<String> compliments;
  final String reviewText;
  final String? moderationStatus;
  final String? visibility;
  final DateTime? createdAt;
  final String? technicianResponse;
  final DateTime? technicianResponseAt;
  final String? technicianResponseModerationStatus;

  const ReviewModel({
    required this.requestId,
    required this.customerId,
    required this.technicianId,
    required this.stars,
    required this.compliments,
    required this.reviewText,
    this.moderationStatus,
    this.visibility,
    this.createdAt,
    this.technicianResponse,
    this.technicianResponseAt,
    this.technicianResponseModerationStatus,
  });

  factory ReviewModel.fromMap(Map<String, dynamic> map) {
    DateTime? parseDate(dynamic value) {
      if (value is String) return DateTime.tryParse(value);
      if (value != null && value.toString().isNotEmpty) {
        return DateTime.tryParse(value.toString());
      }
      return null;
    }

    return ReviewModel(
      requestId: map['requestId'] is String ? map['requestId'] as String : '',
      customerId: map['customerId'] is String ? map['customerId'] as String : '',
      technicianId: map['technicianId'] is String ? map['technicianId'] as String : '',
      stars: map['stars'] is int
          ? map['stars'] as int
          : (map['stars'] is num ? (map['stars'] as num).toInt() : 5),
      compliments: map['compliments'] is List
          ? (map['compliments'] as List).whereType<String>().toList()
          : [],
      reviewText: map['reviewText'] is String ? map['reviewText'] as String : '',
      moderationStatus: map['moderationStatus'] is String ? map['moderationStatus'] as String : null,
      visibility: map['visibility'] is String ? map['visibility'] as String : null,
      createdAt: parseDate(map['createdAt']),
      technicianResponse: map['technicianResponse'] is String ? map['technicianResponse'] as String : null,
      technicianResponseAt: parseDate(map['technicianResponseAt']),
      technicianResponseModerationStatus: map['technicianResponseModerationStatus'] is String
          ? map['technicianResponseModerationStatus'] as String
          : null,
    );
  }

  bool get hasValidResponse =>
      technicianResponse != null &&
      technicianResponse!.trim().isNotEmpty &&
      technicianResponseModerationStatus != 'rejected';
}
