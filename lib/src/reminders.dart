import 'dart:io';

import 'package:flutter/services.dart';

const remindersChannel = MethodChannel('app.keyvault/reminders');

/// Asks for notification permission only when the user turns reminders on.
Future<bool> requestExpiryPermission() async {
  if (!Platform.isAndroid) {
    return true;
  }
  final granted = await remindersChannel.invokeMethod<bool>('requestPermission');
  return granted ?? false;
}

Future<void> scheduleExpiryReminders({
  required bool enabled,
  required bool notify,
  required String title,
  required String body,
}) async {
  if (!Platform.isAndroid) {
    return;
  }
  await remindersChannel.invokeMethod<void>('schedule', {
    'enabled': enabled,
    'notify': notify,
    'title': title,
    'body': body,
  });
}
