import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'services/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: 'assets/env/app.env');

    // debugPrint('ENV FILE LOADED SUCCESSFULLY');

    await SupabaseConfig.initialize();

    // debugPrint('SUPABASE INITIALIZED SUCCESSFULLY');

    runApp(const AustinAquaticApp());
  } catch (e) {
    // debugPrint('INITIALIZATION ERROR: $e');
    // debugPrint('$stackTrace');

    runApp(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Initialization Error:\n$e',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AustinAquaticApp extends StatelessWidget {
  const AustinAquaticApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Austin Aquatic',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const SplashScreen(),
    );
  }
}
