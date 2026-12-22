import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../view/booking/reschedule_cancel_booking_screen.dart';
import '../view/emergency/emergency_eta_estimate.dart';
import '../view/technician/technician_booking_requests_screen.dart';

class PushNotificationService {
  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  final GlobalKey<NavigatorState> navigatorKey;

  PushNotificationService.withNavigator({
    required this.navigatorKey,
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> initialize({required bool enabled}) async {
    try {
      if (enabled) {
        await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        await registerCurrentToken();
      } else {
        await removeCurrentToken();
      }
    } catch (error) {
      debugPrint('PUSH INITIALIZATION ERROR: $error');
    }
    FirebaseMessaging.onMessage.listen((message) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = navigatorKey.currentContext;
        if (context == null) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              message.notification?.title ??
                  message.data['title'] ??
                  'New Fixio notification',
            ),
          ),
        );
      });
    });
    FirebaseMessaging.onMessageOpenedApp.listen(_openMessage);
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openMessage(initialMessage),
      );
    }
  }

  Future<void> setEnabled(bool enabled) async {
    try {
      if (enabled) {
        await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        await registerCurrentToken();
      } else {
        await removeCurrentToken();
      }
    } catch (error) {
      debugPrint('PUSH ENABLEMENT ERROR: $error');
      rethrow;
    }
  }

  Future<void> registerCurrentToken() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final token = await _messaging.getToken();
    if (token == null || token.isEmpty) return;
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('deviceTokens')
          .doc(token.hashCode.toString())
          .set({
            'token': token,
            'platform': defaultTargetPlatform.name,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      debugPrint('PUSH TOKEN FIRESTORE ERROR: ${error.code}');
      rethrow;
    }
  }

  Future<void> removeCurrentToken() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final token = await _messaging.getToken();
    if (token == null) return;
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('deviceTokens')
          .doc(token.hashCode.toString())
          .delete();
    } on FirebaseException catch (error) {
      debugPrint('PUSH TOKEN REMOVAL ERROR: ${error.code}');
    }
  }

  void _openMessage(RemoteMessage message) {
    final bookingId = message.data['bookingId'];
    if (bookingId != null && bookingId.isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      final eventType = message.data['eventType'];
      navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => eventType == 'booking_offer'
              ? Scaffold(
                  appBar: AppBar(title: const Text('Service Booking Offers')),
                  body: TechnicianBookingRequestsScreen(technicianId: uid),
                )
              : RescheduleCancelBookingScreen(bookingId: bookingId),
        ),
      );
      return;
    }

    final requestId = message.data['emergencyRequestId'];
    if (requestId == null || requestId.isEmpty) return;
    navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => EmergencyEtaEstimateScreen(requestId: requestId),
      ),
    );
  }
}
