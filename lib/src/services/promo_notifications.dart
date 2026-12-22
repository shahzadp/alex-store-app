/// The daily offer notification.
///
/// One a day, at 10:00 local time, rotating through [promoNotifications]. The
/// Android side owns the alarm and the rotation index; this file only supplies
/// the copy and asks for the notification permission. The 6-hour floor between
/// two notifications lives there too, because an alarm can be delivered late,
/// re-armed after a reboot and re-scheduled on launch - all reasons the same
/// offer could otherwise arrive twice in a few minutes.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class PromoNotification {
  const PromoNotification({required this.title, required this.body});

  final String title;
  final String body;

  Map<String, String> toJson() => {'title': title, 'body': body};
}

/// The rotation. Several evergreen offers rather than one repeated every day;
/// keep them true without the catalog in hand, since they are compiled in.
const promoNotifications = <PromoNotification>[
  PromoNotification(
    title: 'Fresh from the kitchen',
    body: "Mughal Pakwan's frozen favourites are ready when you are.",
  ),
  PromoNotification(
    title: 'Browse the latest',
    body: 'New products land in the catalog without an app update.',
  ),
  PromoNotification(
    title: 'Order in a few taps',
    body: 'Pick a product, tap Order on WhatsApp, and the message writes itself.',
  ),
  PromoNotification(
    title: 'Saved for later',
    body: 'Your wishlist is still here - pick up where you left off.',
  ),
  PromoNotification(
    title: 'Support local vendors',
    body: 'Every order goes straight to the kitchen that made it.',
  ),
  PromoNotification(
    title: 'Dinner sorted',
    body: 'Roti, kababs and more - Alex Store is a few taps away.',
  ),
];

class PromoNotifications {
  const PromoNotifications._();

  static const _channel = MethodChannel('alex_store/notifications');

  /// Hands the rotation to Android, asks for permission, and arms the alarm.
  ///
  /// Never throws: a device that cannot notify is still a working storefront.
  static Future<void> init({
    List<PromoNotification> promos = promoNotifications,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('sync', {
        'promos': jsonEncode([for (final promo in promos) promo.toJson()]),
      });
      await _channel.invokeMethod<bool>('requestPermission');
    } on MissingPluginException {
      // A test host, or a build without the Android channel: nothing to do.
    } on PlatformException {
      // A denied permission or a dead alarm service must not take the app down.
    }
  }
}
