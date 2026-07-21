class TimeSlot {
  final String id;
  final String day;
  final int? slotNumber;
  final String startTime;
  final String endTime;
  final bool isBreak;
  final String? label;

  TimeSlot({
    required this.id,
    required this.day,
    this.slotNumber,
    required this.startTime,
    required this.endTime,
    required this.isBreak,
    this.label,
  });

  factory TimeSlot.fromJson(Map<String, dynamic> json) {
    return TimeSlot(
      id: json['id']?.toString() ?? '',
      day: json['day']?.toString() ?? '',
      slotNumber: json['slot_number'] is int ? json['slot_number'] : int.tryParse(json['slot_number']?.toString() ?? ''),
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      isBreak: json['is_break'] == true || json['is_break'] == 1,
      label: json['label']?.toString(),
    );
  }

  String get timeRange => '${startTime.substring(0, 5)} - ${endTime.substring(0, 5)}';
}

class ScheduleRow {
  final String id;
  final String semesterId;
  final String classId;
  final String timeSlotId;
  final String teacherId;
  final String subjectId;
  final String? teacherName;
  final String? subjectName;
  final String? day;
  final String? startTime;
  final String? endTime;
  final String? className;

  ScheduleRow({
    required this.id,
    required this.semesterId,
    required this.classId,
    required this.timeSlotId,
    required this.teacherId,
    required this.subjectId,
    this.teacherName,
    this.subjectName,
    this.day,
    this.startTime,
    this.endTime,
    this.className,
  });

  factory ScheduleRow.fromJson(Map<String, dynamic> json) {
    return ScheduleRow(
      id: json['id']?.toString() ?? '',
      semesterId: json['academic_year_id']?.toString() ?? '',
      classId: json['class_id']?.toString() ?? '',
      timeSlotId: json['time_slot_id']?.toString() ?? '',
      teacherId: json['teacher_id']?.toString() ?? '',
      subjectId: json['subject_id']?.toString() ?? '',
      teacherName: json['teacher_name']?.toString(),
      subjectName: json['subject_name']?.toString(),
      day: json['day']?.toString(),
      startTime: json['start_time']?.toString(),
      endTime: json['end_time']?.toString(),
      className: json['class_name']?.toString(),
    );
  }
}
