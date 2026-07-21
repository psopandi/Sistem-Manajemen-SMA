import 'dart:convert';

class Report {
  final String id;
  final String studentId;
  final String semesterId;
  final String classId;
  final Map<String, double> subjectScores;
  final double? finalScore;
  final String status; // draft, published, archived
  final String? generatedBy;
  final String? validatedBy;
  final DateTime? generatedAt;
  final DateTime? validatedAt;
  final String? signedByKm;
  final DateTime? signedAt;

  Report({
    required this.id,
    required this.studentId,
    required this.semesterId,
    required this.classId,
    required this.subjectScores,
    this.finalScore,
    this.status = 'draft',
    this.generatedBy,
    this.validatedBy,
    this.generatedAt,
    this.validatedAt,
    this.signedByKm,
    this.signedAt,
  });

  factory Report.fromJson(Map<String, dynamic> json) {
    Map<String, double> scores = {};
    if (json['subject_scores'] is String) {
      final decoded = jsonDecode(json['subject_scores'] as String);
      if (decoded is Map) {
        scores = decoded.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
      }
    } else if (json['subject_scores'] is Map) {
      scores = (json['subject_scores'] as Map).map(
        (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
      );
    }

    return Report(
      id: json['id'],
      studentId: json['student_id'],
      semesterId: json['semester_id'],
      classId: json['class_id'],
      subjectScores: scores,
      finalScore: (json['final_score'] as num?)?.toDouble(),
      status: json['status'] ?? 'draft',
      generatedBy: json['generated_by'],
      validatedBy: json['validated_by'],
      generatedAt: json['generated_at'] != null ? DateTime.tryParse(json['generated_at']) : null,
      validatedAt: json['validated_at'] != null ? DateTime.tryParse(json['validated_at']) : null,
      signedByKm: json['signed_by_ks'],
      signedAt: json['signed_at'] != null ? DateTime.tryParse(json['signed_at']) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'student_id': studentId,
        'semester_id': semesterId,
        'class_id': classId,
        'subject_scores': subjectScores,
        'final_score': finalScore,
        'status': status,
        'generated_by': generatedBy,
        'validated_by': validatedBy,
        'generated_at': generatedAt?.toIso8601String(),
        'validated_at': validatedAt?.toIso8601String(),
        'signed_by_km': signedByKm,
        'signed_at': signedAt?.toIso8601String(),
      };
}
