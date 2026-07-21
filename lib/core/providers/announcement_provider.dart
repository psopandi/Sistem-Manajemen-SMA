import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/announcement/services/announcement_service.dart';

final announcementServiceProvider = Provider<AnnouncementService>((ref) {
  final service = AnnouncementService();
  ref.onDispose(() => service.dispose());
  return service;
});

final unreadAnnouncementCountProvider = StreamProvider.autoDispose<int>((ref) {
  final service = ref.watch(announcementServiceProvider);
  final seenCount = ref.watch(_seenAnnouncementCountProvider);

  return service.streamAnnouncements().map((list) {
    final total = list.length;
    final unread = total - seenCount;
    return unread > 0 ? unread : 0;
  });
});

final _seenAnnouncementCountProvider = StateProvider<int>((ref) => 0);
