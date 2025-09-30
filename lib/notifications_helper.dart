import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:hive/hive.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'dart:typed_data';
import 'dart:async';

class NotificationsHelper {
  static final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  
  static bool _initialized = false;
  static Timer? _intervalTimer;
  
  // Alarm IDs for different types of notifications
  static const int DAILY_ALARM_ID = 0;
  static const int INTERVAL_ALARM_ID = 1;

  // Initialize the notifications plugin
  static Future<void> initialize() async {
    if (_initialized) return;

    // Initialize timezone data
    tz.initializeTimeZones();
    
    // Initialize Android Alarm Manager
    await AndroidAlarmManager.initialize();

    // Android initialization settings
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS initialization settings
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestSoundPermission: true,
      requestBadgePermission: true,
      requestAlertPermission: true,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Request permissions
    await _requestNotificationPermissions();
    
    _initialized = true;
  }

  // Handle notification tap
  static void _onNotificationTapped(NotificationResponse response) async {
    print('Notification tapped: ${response.payload}');
  }

  // Request notification permissions (enhanced version from second file)
  static Future<bool> _requestNotificationPermissions() async {
    // For Android 13+ (API 33+)
    if (await Permission.notification.isDenied) {
      final status = await Permission.notification.request();
      return status == PermissionStatus.granted;
    }
    
    // For iOS
    final bool? result = await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
    
    return result ?? true;
  }

  // Check if notifications are enabled in device settings
  static Future<bool> areNotificationsEnabled() async {
    final bool? enabled = await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.areNotificationsEnabled();
    return enabled ?? false;
  }

  // ✅ ENHANCED METHOD: Update interval and reschedule automatically
  static Future<void> updateReminderInterval(int intervalMinutes) async {
    try {
      await initialize();
      
      // Store the new interval in Hive
      final settingsBox = await Hive.openBox('settings');
      await settingsBox.put('reminderInterval', intervalMinutes);
      
      // Cancel any existing interval alarms/timers
      await cancelIntervalNotifications();
      
      // If interval is 0 or negative, just cancel and return
      if (intervalMinutes <= 0) {
        print('Interval notifications disabled');
        return;
      }
      
      // Check if notifications are enabled
      final bool notificationsEnabled = settingsBox.get('notifications', defaultValue: false);
      if (!notificationsEnabled) {
        print('Notifications disabled - interval not scheduled');
        return;
      }
      
      // Schedule new interval alarm using AndroidAlarmManager
      await AndroidAlarmManager.periodic(
        Duration(minutes: intervalMinutes),
        INTERVAL_ALARM_ID,
        triggerIntervalNotification,
        exact: true,
        wakeup: true,
        rescheduleOnReboot: true,
      );
      
      print('✅ Interval notification updated: Every $intervalMinutes minutes');
      
    } catch (e) {
      print('❌ Error updating reminder interval: $e');
      throw Exception('Error updating reminder interval: $e');
    }
  }

  // ✅ CALLBACK FUNCTION: This gets called by AndroidAlarmManager
  @pragma('vm:entry-point')
  static Future<void> triggerIntervalNotification() async {
    try {
      print('🔔 Triggering interval notification...');
      
      // Get the current interval from Hive
      final settingsBox = await Hive.openBox('settings');
      final int intervalMinutes = settingsBox.get('reminderInterval', defaultValue: 30);
      final bool soundEnabled = settingsBox.get('sound', defaultValue: true);
      
      // Show the notification
      await _flutterLocalNotificationsPlugin.show(
        INTERVAL_ALARM_ID,
        'Time to Reflect 🧠',
        'What did you do in the last $intervalMinutes minutes?',
        NotificationDetails(
          android: AndroidNotificationDetails(
            'interval_channel',
            'Interval Reminders',
            channelDescription: 'Reminders based on user-set interval',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            playSound: soundEnabled,
            enableVibration: true,
            color: const Color(0xFF9C27B0),
            styleInformation: BigTextStyleInformation(
              'Take a moment to reflect on what you\'ve accomplished in the last $intervalMinutes minutes.',
              htmlFormatBigText: true,
              contentTitle: 'Time to Reflect 🧠',
              htmlFormatContentTitle: true,
            ),
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: soundEnabled,
            sound: soundEnabled ? 'default' : null,
            subtitle: 'MindPing Interval Reminder',
          ),
        ),
        payload: 'interval_reminder_$intervalMinutes',
      );
      
      print('✅ Interval notification shown for $intervalMinutes minutes');
      
    } catch (e) {
      print('❌ Error in triggerIntervalNotification: $e');
    }
  }

  // ✅ GET CURRENT INTERVAL: Useful for displaying in UI
  static Future<int> getCurrentInterval() async {
    try {
      final settingsBox = await Hive.openBox('settings');
      return settingsBox.get('reminderInterval', defaultValue: 30);
    } catch (e) {
      print('Error getting current interval: $e');
      return 30; // default fallback
    }
  }

  // ✅ CANCEL INTERVAL NOTIFICATIONS: Clean up method
  static Future<void> cancelIntervalNotifications() async {
    try {
      // Cancel Android alarm
      await AndroidAlarmManager.cancel(INTERVAL_ALARM_ID);
      
      // Cancel any existing timer (fallback)
      _intervalTimer?.cancel();
      _intervalTimer = null;
      
      // Cancel pending local notifications with interval ID
      await _flutterLocalNotificationsPlugin.cancel(INTERVAL_ALARM_ID);
      
      print('✅ Interval notifications cancelled');
    } catch (e) {
      print('❌ Error cancelling interval notifications: $e');
    }
  }

  // ✅ CHECK IF INTERVAL IS ACTIVE: For UI status
  static Future<bool> isIntervalActive() async {
    try {
      final settingsBox = await Hive.openBox('settings');
      final int interval = settingsBox.get('reminderInterval', defaultValue: 0);
      final bool notificationsEnabled = settingsBox.get('notifications', defaultValue: false);
      
      return interval > 0 && notificationsEnabled;
    } catch (e) {
      print('Error checking interval status: $e');
      return false;
    }
  }
  // Calculate next instance of the specified time
  static tz.TZDateTime _nextInstanceOfTime(TimeOfDay time) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    
    // If the scheduled time is in the past, schedule for next day
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    
    return scheduled;
  }

  // DEPRECATED: Use updateReminderInterval() instead
  @Deprecated('Use updateReminderInterval() for better Android alarm management')
  static void scheduleCustomInterval(int intervalMinutes) {
    _intervalTimer?.cancel();
    if (intervalMinutes <= 0) return;
    _intervalTimer = Timer.periodic(Duration(minutes: intervalMinutes), (timer) async {
      await _flutterLocalNotificationsPlugin.show(
        1,
        'Time to Reflect',
        'What did you do in the last $intervalMinutes minutes?',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'interval_channel',
            'Interval Reminders',
            channelDescription: 'Reminders based on user-set interval',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    });
  }

  // Enhanced notification status (from second file)
  static Future<Map<String, dynamic>> getNotificationStatus() async {
    try {
      await initialize();
      
      final List<PendingNotificationRequest> pending = await getPendingNotifications();
      final bool deviceEnabled = await areNotificationsEnabled();
      final settingsBox = Hive.box('settings');
      final bool appEnabled = settingsBox.get('notifications', defaultValue: false);
      final int currentInterval = settingsBox.get('reminderInterval', defaultValue: 30);
      final bool intervalActive = await isIntervalActive();
      
      return {
        'deviceEnabled': deviceEnabled,
        'appEnabled': appEnabled,
        'pendingCount': pending.length,
        'currentInterval': currentInterval,
        'intervalActive': intervalActive,
        'pendingNotifications': pending.map((n) => {
          'id': n.id,
          'title': n.title,
          'body': n.body,
        }).toList(),
      };
    } catch (e) {
      print('Error getting notification status: $e');
      return {
        'deviceEnabled': false,
        'appEnabled': false,
        'pendingCount': 0,
        'currentInterval': 30,
        'intervalActive': false,
        'pendingNotifications': [],
        'error': e.toString(),
      };
    }
  }

  // Request notification permissions (public method)
  static Future<bool> requestPermissions() async {
    try {
      await initialize();
      return await _requestNotificationPermissions();
    } catch (e) {
      print('Error requesting permissions: $e');
      return false;
    }
  }

  // Cancel all notifications
  static Future<void> cancelAllNotifications() async {
    try {
      _intervalTimer?.cancel();
      await AndroidAlarmManager.cancel(DAILY_ALARM_ID);
      await AndroidAlarmManager.cancel(INTERVAL_ALARM_ID);
      await _flutterLocalNotificationsPlugin.cancelAll();
      print('All notifications cancelled');
    } catch (e) {
      print('Error cancelling notifications: $e');
    }
  }

  // Cancel specific notification
  static Future<void> cancelNotification(int id) async {
    try {
      await _flutterLocalNotificationsPlugin.cancel(id);
      print('Notification $id cancelled');
    } catch (e) {
      print('Error cancelling notification $id: $e');
    }
  }

  // Get pending notifications (for debugging)
  static Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    try {
      return await _flutterLocalNotificationsPlugin.pendingNotificationRequests();
    } catch (e) {
      print('Error getting pending notifications: $e');
      return [];
    }
  }

  // Show immediate notification (enhanced version)
  static Future<void> showImmediateNotification({
    required String title,
    required String body,
    int id = 999,
  }) async {
    try {
      await initialize();

      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'mindping_immediate',
        'MindPing Immediate',
        channelDescription: 'Immediate notifications from MindPing',
        importance: Importance.high,
        priority: Priority.high,
        showWhen: true,
        icon: '@mipmap/ic_launcher',
      );

      const DarwinNotificationDetails iOSDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iOSDetails,
      );

      await _flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        notificationDetails,
      );

      print('Immediate notification shown: $title');
    } catch (e) {
      print('Error showing immediate notification: $e');
    }
  }

  // Show test notification (from second file)
  static Future<void> showTestNotification() async {
    try {
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'test_notification',
        'Test Notification',
        channelDescription: 'Test notification for debugging',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );

      const DarwinNotificationDetails iOSDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: iOSDetails,
      );

      await _flutterLocalNotificationsPlugin.show(
        999, // test notification ID
        'MindPing Test 🧪',
        'This is a test notification to check if everything is working correctly!',
        platformDetails,
        payload: 'test_notification',
      );
    } catch (e) {
      print('Error showing test notification: $e');
    }
  }

  // Helper method to format TimeOfDay
  static String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
  
  static Future<bool> isNotificationScheduled(int id) async {
    try {
      final List<PendingNotificationRequest> pendingNotifications = 
          await _flutterLocalNotificationsPlugin.pendingNotificationRequests();
      return pendingNotifications.any((notification) => notification.id == id);
    } catch (e) {
      print('Error checking notification status: $e');
      return false;
    }
  }
}