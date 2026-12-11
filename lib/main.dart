import 'package:flutter/material.dart';
import 'view/emergency/emergency_progress_screen.dart';
import 'package:fixio/view/emergency/escalate_delayed_request_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:fixio/view/booking/booking_screen.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'view/booking/schedule_estimate_screen.dart';
import 'view/favourites/favourite_technicians_screen.dart';
import 'package:fixio/view/booking/booking_history_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fixio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0066FF)),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
      ),
      home: const EmergencyProgressScreen(),
    );
  }
}
