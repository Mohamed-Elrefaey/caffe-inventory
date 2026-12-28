import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/neo_theme.dart';
import 'presentation/public/public_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  runApp(const ProviderScope(child: CoffeeInventoryApp()));
}

class CoffeeInventoryApp extends ConsumerWidget {
  const CoffeeInventoryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final cairoText = GoogleFonts.cairoTextTheme();

    ThemeData buildTheme(Brightness brightness) {
      final isDark = brightness == Brightness.dark;
      final bg = isDark ? NeoColors.darkBg : NeoColors.lightBg;
      final text = isDark ? NeoColors.darkText : NeoColors.lightText;
      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6F4E37),
          brightness: brightness,
          surface: bg,
        ),
        textTheme: cairoText.apply(bodyColor: text, displayColor: text),
        cardColor: bg,
        dividerColor: isDark ? NeoColors.darkDivider : NeoColors.lightDivider,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: bg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: isDark ? NeoColors.darkDivider : NeoColors.lightDivider,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: isDark ? NeoColors.darkDivider : NeoColors.lightDivider,
            ),
          ),
          labelStyle: TextStyle(
            color: isDark ? NeoColors.darkTextSub : NeoColors.lightTextSub,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6F4E37),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        dialogTheme: DialogThemeData(backgroundColor: bg),
      );
    }

    return MaterialApp(
      title: 'Caffè Stock',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      locale: const Locale('ar'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ar'), Locale('en')],
      home: const PublicShell(),
    );
  }
}
