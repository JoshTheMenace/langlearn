import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app/app.dart';
import 'core/config.dart';
import 'core/database/database.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment configuration
  await AppConfig.initialize();

  // Initialize Hive for preferences
  await Hive.initFlutter();

  // Initialize database
  await AppDatabase.instance.database;

  runApp(
    const ProviderScope(
      child: LangLearnApp(),
    ),
  );
}
