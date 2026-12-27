import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'map_screen.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_KEY'); // publishable / anon

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: _url, publishableKey: _key);
  runApp(MaterialApp(
    title: 'Ціни на пальне',
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    home: const MapScreen(),
  ));
}
