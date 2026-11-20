import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/hr_repository.dart';
import 'data/hr_storage.dart';
import 'providers/hr_providers.dart';

Future<void> main() async {
  // Needed before using plugins (shared_preferences) ahead of runApp.
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPrefsStorage.open();

  // ProviderScope stores the state of all Riverpod providers.
  // Here we give the repository device storage, so data survives restarts.
  runApp(
    ProviderScope(
      overrides: [
        hrRepositoryProvider.overrideWithValue(HrRepository(storage: storage)),
      ],
      child: const MyApp(),
    ),
  );
}
