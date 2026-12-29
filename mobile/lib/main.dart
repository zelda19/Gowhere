import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'services/gowhere_api.dart';
import 'services/local_store.dart';
import 'theme/gowhere_theme.dart';

void main() {
  runApp(const GoWhereApp());
}

class GoWhereApp extends StatefulWidget {
  const GoWhereApp({
    super.key,
    this.api,
    this.localStore,
  });

  final GoWhereApi? api;
  final LocalStore? localStore;

  @override
  State<GoWhereApp> createState() => _GoWhereAppState();
}

class _GoWhereAppState extends State<GoWhereApp> {
  late final ThemeData _theme;
  late final GoWhereApi _api;
  late final LocalStore _localStore;

  @override
  void initState() {
    super.initState();
    _theme = buildGoWhereTheme();
    _api = widget.api ?? GoWhereApi();
    _localStore = widget.localStore ?? LocalStore();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CroWhere',
      debugShowCheckedModeBanner: false,
      theme: _theme,
      home: HomeScreen(
        api: _api,
        localStore: _localStore,
      ),
    );
  }
}
