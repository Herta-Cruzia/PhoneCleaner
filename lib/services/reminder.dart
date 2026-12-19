import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// A weekly nudge to open the app. It never cleans anything by itself:
/// deleting files always needs the user's confirmation.
class Reminder {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _id = 1;
  static bool _ready = false;

  static Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  /// Returns false when the user denied notification permission.
  static Future<bool> enable() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final granted =
        (await android?.requestNotificationsPermission()) ??
        (await ios?.requestPermissions(alert: true)) ??
        true;
    if (!granted) return false;
    await _plugin.periodicallyShow(
      id: _id,
      title: 'Time for a quick tidy',
      body: 'Run a scan and see what you can clear.',
      repeatInterval: RepeatInterval.weekly,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'tidy_weekly',
          'Weekly reminder',
          channelDescription: 'A weekly reminder to run a scan',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  }

  static Future<void> disable() async {
    await _init();
    await _plugin.cancel(id: _id);
  }
}
