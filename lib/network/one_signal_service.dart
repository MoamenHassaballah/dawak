import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

class OneSignalService {
  static const String _appId = 'a302c60e-dae9-43e9-9c92-df5ed899b2ce';

  static bool _initialized = false;
  static bool _isOnHomePage = false;
  static final ValueNotifier<int> notificationClickVersion = ValueNotifier(0);

  static Future<void> initialize() async {
    if (_initialized) return;

    OneSignal.Debug.setLogLevel(OSLogLevel.verbose);

    await OneSignal.initialize(_appId);

    _setupNotificationListeners();

    _initialized = true;

    debugPrint('OneSignal initialized successfully.');
  }

  static void setHomePageVisibility(bool isVisible) {
    _isOnHomePage = isVisible;
  }

  static void _setupNotificationListeners() {
    // Notification received while app is open.
    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      final notification = event.notification;
      // Suppress notifications on the Home Page.
      if (_isOnHomePage) {
        event.preventDefault();

        debugPrint('Notification suppressed on Home Page.');
        return;
      }

      debugPrint('Foreground notification: ${notification.title}');

      debugPrint('Body: ${notification.body}');

      debugPrint('Data: ${notification.additionalData}');

      // By default, OneSignal displays the notification.
    });

    // Notification clicked.
    OneSignal.Notifications.addClickListener((event) {
      final notification = event.notification;
      final data = notification.additionalData ?? {};

      notificationClickVersion.value++;
      debugPrint('Notification clicked.');
      debugPrint('Title: ${notification.title}');
      debugPrint('Additional data: $data');

      _handleNotificationNavigation(data);
    });
  }

  static void _handleNotificationNavigation(Map<String, dynamic> data) {
    final type = data['type'];

    switch (type) {
      case 'new_request':
        debugPrint('Navigate to pharmacy requests.');
        break;

      case 'request_response':
        debugPrint('Navigate to patient request details.');
        break;

      default:
        debugPrint('Unknown notification type: $type');
    }

    // Connect your app's navigation here.
  }

  // Associate the device with the authenticated user.
  static Future<void> identifyUser({
    required String userId,
    required String accountType,
  }) async {
    if (!_initialized) {
      throw Exception('OneSignal is not initialized.');
    }

    await OneSignal.login(userId);

    OneSignal.User.addTags({'account_type': accountType});

    debugPrint('OneSignal user identified: $userId');
    debugPrint('Account type: $accountType');
  }

  // Ask the user for notification permission.
  static Future<void> requestPermission() async {
    await OneSignal.Notifications.requestPermission(false);
  }

  // Unlink the device when the user logs out.
  static Future<void> logout() async {
    _isOnHomePage = false;
    if (!_initialized) return;

    await OneSignal.logout();

    debugPrint('OneSignal user logged out.');
  }

  static String? get subscriptionId {
    return OneSignal.User.pushSubscription.id;
  }

  static String? get pushToken {
    return OneSignal.User.pushSubscription.token;
  }

  static bool get isSubscribed {
    return OneSignal.User.pushSubscription.optedIn ?? false;
  }
}
