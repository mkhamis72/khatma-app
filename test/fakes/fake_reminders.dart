import 'package:khatma/core/reminders/reminder_service.dart';

class FakeReminders implements ReminderService {
  FakeReminders({this.allowed = true});

  bool allowed;

  /// The scheduled time as (hour, minute), or null when none.
  (int, int)? scheduled;

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> scheduleDaily(int hour, int minute) async =>
      scheduled = (hour, minute);

  @override
  Future<void> cancel() async => scheduled = null;
}
