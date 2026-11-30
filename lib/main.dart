import 'package:firebase_auth/firebase_auth.dart';
import 'package:fixio/view/authentication/auth_wrapper.dart';
import 'package:fixio/view/booking/booking_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart'
    show FirebaseOptions, Firebase;
import 'firebase_options.dart';
import 'package:fixio/view/authentication/register_screen.dart';
import 'package:fixio/view/welcome_screen.dart';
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

      home: const SplashScreen(),

    );
  }
}
