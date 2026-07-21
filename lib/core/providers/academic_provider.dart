import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/academic_config/services/academic_service.dart';
import '../../features/academic_config/services/schedule_service.dart';
import '../../features/academic_config/models/academic_models.dart';

final academicServiceProvider = Provider((ref) => AcademicService());
final scheduleServiceProvider = Provider((ref) => ScheduleService());

final semestersProvider = FutureProvider.autoDispose<List<Semester>>((ref) async {
  final service = ref.watch(academicServiceProvider);
  return service.getActiveSemesters();
});

final departmentsProvider = FutureProvider.autoDispose<List<Department>>((ref) async {
  final service = ref.watch(academicServiceProvider);
  return service.getDepartments();
});

final activeSemesterProvider = FutureProvider.autoDispose<Semester?>((ref) async {
  final semesters = await ref.watch(semestersProvider.future);
  try {
    return semesters.firstWhere((s) => s.isActive);
  } catch (_) {
    return semesters.isNotEmpty ? semesters.first : null;
  }
});
