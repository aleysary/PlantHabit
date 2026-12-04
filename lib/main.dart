import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config.dart';
import 'data/repositories/in_memory.dart';
import 'data/repositories/repositories.dart';
import 'data/repositories/supabase.dart';
import 'state/app_state.dart';

/// Set to true to log in to the demo account with ~5 weeks of sample habits
/// and history. False shows the app exactly as a brand-new user sees it.
const kShowSampleGarden = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));

  final AuthRepository auth;
  final GardenRepository garden;
  if (kUseSupabase) {
    // Real accounts and data. Sessions are kept on the device, so users stay
    // logged in between launches.
    await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabasePublishableKey);
    auth = SupabaseAuthRepository();
    garden = SupabaseGardenRepository();
  } else {
    auth = InMemoryAuthRepository();
    garden = InMemoryGardenRepository(seedDemoGarden: kShowSampleGarden);
  }

  final state = AppState(
    auth: auth,
    garden: garden,
    // Progress emails (story 24) and app updates (story 25) are still demos.
    email: FakeEmailService(),
    updates: FakeUpdateService(),
  );
  state.bootstrap();

  runApp(ChangeNotifierProvider<AppState>.value(value: state, child: const VerdantApp()));
}
