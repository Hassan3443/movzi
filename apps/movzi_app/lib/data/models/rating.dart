import 'json_utils.dart';

/// The shipper's rating of the driver. Below 3 stars the API flags the job
/// for the ops dispute queue, which is why the UI warns before sending one.
class JobRating {
  const JobRating({
    required this.stars,
    required this.tags,
    this.comment,
    this.createdAt,
  });

  final int stars;
  final List<String> tags;
  final String? comment;
  final DateTime? createdAt;

  bool get flagsForReview => stars < 3;

  factory JobRating.fromJson(Map<String, Object?> json) {
    return JobRating(
      stars: readInt(json['stars']),
      tags: readStringList(json['tags']),
      comment: readStringOrNull(json['comment']),
      createdAt: readDate(json['createdAt']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'stars': stars,
        'tags': tags,
        if (comment != null && comment!.trim().isNotEmpty) 'comment': comment!.trim(),
      };
}
