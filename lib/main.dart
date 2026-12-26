import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/repository/booking_repository_impl.dart';
import 'package:fixio/repository/additional_charge_repository.dart';
import 'package:fixio/repository/additional_charge_repository_impl.dart';
import 'package:fixio/repository/emergency_repository.dart';
import 'package:fixio/repository/emergency_repository_impl.dart';
import 'package:fixio/repository/favourite_repository.dart';
import 'package:fixio/repository/favourite_repository_impl.dart';
import 'package:fixio/repository/service_repository.dart';
import 'package:fixio/repository/service_repository_impl.dart';
import 'package:fixio/repository/technician_repository.dart';
import 'package:fixio/repository/user_repository.dart';
import 'package:fixio/repository/user_repository_impl.dart';
import 'package:fixio/services/booking_firestore_service.dart';
import 'package:fixio/services/additional_charge_firestore_service.dart';
import 'package:fixio/services/emergency_firestore_service.dart';
import 'package:fixio/services/favourite_firestore_service.dart';
import 'package:fixio/services/fixio_api_client.dart';
import 'package:fixio/services/firestore_service.dart';
import 'package:fixio/services/galli_maps_startup.dart';
import 'package:fixio/services/service_firestore_service.dart';
import 'package:fixio/services/technician_profile_functions_service.dart';
import 'package:fixio/view/authentication/auth_wrapper.dart';
import 'package:fixio/viewmodel/auth_viewmodel.dart';
import 'package:fixio/viewmodel/booking_viewmodel.dart';
import 'package:fixio/viewmodel/categories_viewmodel.dart';
import 'package:fixio/viewmodel/earnings_viewmodel.dart';
import 'package:fixio/viewmodel/emergency_viewmodel.dart';
import 'package:fixio/viewmodel/favourite_viewmodel.dart';
import 'package:fixio/viewmodel/withdrawal_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:fixio/services/technician_firestore_service.dart';
import 'package:fixio/repository/technician_repository_impl.dart';
import 'package:fixio/viewmodel/technician_viewmodel.dart';

import 'theme/app_theme.dart';
import 'viewmodel/appearance_viewmodel.dart';

import 'firebase_options.dart';
import 'services/push_notification_service.dart';
import 'constants/app_config.dart';

import 'package:galli_maps_package/galli_maps_package.dart';

final fixioNavigatorKey = GlobalKey<NavigatorState>();
late final PushNotificationService fixioPushNotifications;
final Set<String> fixioPushInitializedUsers = {};

@pragma('vm:entry-point')
Future<void> fixioFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await GalliMapsStartup(
    accessToken: AppConfig.galliMapsAccessToken,
    initializeSdk: (accessToken) =>
        GalliMaps.initialize(accessToken: accessToken),
  ).initialize();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final preferences = await SharedPreferences.getInstance();
  final appearance = AppearanceViewModel(preferences)..load();
  FirebaseMessaging.onBackgroundMessage(
    fixioFirebaseMessagingBackgroundHandler,
  );
  fixioPushNotifications = PushNotificationService.withNavigator(
    navigatorKey: fixioNavigatorKey,
  );
  final currentUid = FirebaseAuth.instance.currentUser?.uid;
  if (currentUid != null) {
    try {
      final userSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .get();
      final enabled =
          userSnapshot.data()?['pushNotificationsEnabled'] as bool? ?? true;
      await fixioPushNotifications.initialize(enabled: enabled);
    } catch (error) {
      debugPrint('PUSH STARTUP SETUP ERROR: $error');
    }
  }

  runApp(
    ChangeNotifierProvider.value(
      value: appearance,
      child: MultiProvider(
        providers: [
          Provider<FixioApiClient>(
            create: (_) => FixioApiClient(),
            dispose: (_, apiClient) => apiClient.close(),
          ),
          Provider<UserRepository>(
            create: (_) => UserRepositoryImpl(FirestoreService()),
          ),
          Provider<BookingRepository>(
            create: (_) => BookingRepositoryImpl(BookingFirestoreService()),
          ),
          Provider<AdditionalChargeRepository>(
            create: (context) => AdditionalChargeRepositoryImpl(
              AdditionalChargeFirestoreService(
                apiClient: context.read<FixioApiClient>(),
              ),
            ),
          ),
          Provider<EmergencyRepository>(
            create: (context) => EmergencyRepositoryImpl(
              EmergencyFirestoreService(
                apiClient: context.read<FixioApiClient>(),
              ),
            ),
          ),
          Provider<FavouriteRepository>(
            create: (context) => FavouriteRepositoryImpl(
              FavouriteFirestoreService(
                profileFunctionsService: TechnicianProfileFunctionsService(
                  apiClient: context.read<FixioApiClient>(),
                ),
              ),
            ),
          ),
          Provider<ServiceRepository>(
            create: (_) => ServiceRepositoryImpl(ServiceFirestoreService()),
          ),
          Provider<AuthViewModel>(
            create: (context) =>
                AuthViewModel(userRepository: context.read<UserRepository>()),
          ),
          ChangeNotifierProvider<CategoryViewModel>(
            create: (_) => CategoryViewModel()..loadCategories(),
          ),
          Provider<TechnicianRepository>(
            create: (context) => TechnicianRepositoryImpl(
              TechnicianFirestoreService(),
              profileFunctionsService: TechnicianProfileFunctionsService(
                apiClient: context.read<FixioApiClient>(),
              ),
            ),
          ),
          ChangeNotifierProvider<TechnicianViewModel>(
            create: (context) => TechnicianViewModel(
              technicianRepository: context.read<TechnicianRepository>(),
            ),
          ),
          ChangeNotifierProvider<BookingViewModel>(
            create: (context) => BookingViewModel(
              bookingRepository: context.read<BookingRepository>(),
            ),
          ),
          ChangeNotifierProvider<EmergencyViewModel>(
            create: (context) => EmergencyViewModel(
              emergencyRepository: context.read<EmergencyRepository>(),
            ),
          ),
          ChangeNotifierProvider<FavouriteViewModel>(
            create: (context) => FavouriteViewModel(
              favouriteRepository: context.read<FavouriteRepository>(),
            ),
          ),
          ChangeNotifierProvider<EarningsViewModel>(
            create: (_) => EarningsViewModel(),
          ),
          ChangeNotifierProvider<WithdrawalViewModel>(
            create: (_) => WithdrawalViewModel(),
          ),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppearanceViewModel>(
      builder: (context, appearance, _) {
        return MaterialApp(
          title: 'Fixio',
          debugShowCheckedModeBanner: false,
          navigatorKey: fixioNavigatorKey,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(appearance.textScale),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          theme: AppTheme.light(),
          home: const AuthWrapper(),
        );
      },
    );
  }
}
