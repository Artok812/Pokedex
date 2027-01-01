import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'services/poke_api_service.dart';
import 'services/team_storage_service.dart';
import 'services/roster_storage_service.dart';
import 'services/regional_dex_storage_service.dart';
import 'services/fakemon_storage_service.dart';
import 'services/logger_service.dart';
import 'providers/pokemon_provider.dart';
import 'providers/team_provider.dart';
import 'providers/roster_provider.dart';
import 'providers/regional_dex_provider.dart';
import 'screens/home_screen.dart';
import 'services/update_service.dart';
import 'utils/app_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Global Flutter framework error handler
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    LoggerService.error(
      'Unhandled Flutter framework error: ${details.exceptionAsString()}',
      details.exception,
      details.stack,
    );
  };

  // Global platform/async error handler
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    LoggerService.error('Unhandled platform/async error: $error', error, stack);
    return true;
  };

  await Hive.initFlutter();
  await Hive.openBox<String>('ui_state_box');
  await TeamStorageService.init();
  await RosterStorageService.init();
  await RegionalDexStorageService.init();
  await FakemonStorageService.init();
  if (!kIsWeb) {
    await UpdateService.initializeLocalImagesPath();
  }
  runApp(const PokedexApp());
}

class PokedexApp extends StatelessWidget {
  const PokedexApp({super.key});

  @override
  Widget build(BuildContext context) {
    final apiService = PokeApiService();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => PokemonProvider(apiService),
        ),
        ChangeNotifierProvider(
          create: (_) => TeamProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => RosterProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => RegionalDexProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => UpdateService(),
        ),
      ],
      child: MaterialApp(
        title: 'Infer',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(),
        home: const HomeScreen(),
      ),
    );
  }

  ThemeData _buildTheme() {
    final baseTheme = ThemeData.dark();

    return baseTheme.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.primary,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.accent,
        surface: AppColors.surface,
        error: Colors.redAccent,
      ),
      textTheme: GoogleFonts.outfitTextTheme(baseTheme.textTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        elevation: 0,
        titleTextStyle: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return GoogleFonts.outfit(
              color: AppColors.accent,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            );
          }
          return GoogleFonts.outfit(
            color: Colors.grey[500],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentTextStyle: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 14,
        ),
      ),
    );
  }
}
