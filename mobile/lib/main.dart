import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:dio/dio.dart';

import 'core/api/mobile_api_client.dart';
import 'core/auth/mobile_session.dart';
import 'core/auth/session_store.dart';
import 'features/auth/login_page.dart';
import 'features/home/home_page.dart';
import 'core/ui/app_theme.dart';

void main() => runApp(const DimSumAttendanceApp());

class DimSumAttendanceApp extends StatefulWidget {
  const DimSumAttendanceApp({super.key});

  @override
  State<DimSumAttendanceApp> createState() => _DimSumAttendanceAppState();
}

class _DimSumAttendanceAppState extends State<DimSumAttendanceApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _client = MobileApiClient();
  final _store = const SessionStore(FlutterSecureStorage());
  MobileSession? _session;
  MobileSession? _quickSession;
  String? _deviceId;
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    _client.onUnauthorized = _expireSession;
    _restore();
  }

  Future<void> _expireSession() async {
    await _store.clear();
    await _store.clearQuickAccess();
    _client.authenticate(null);
    if (mounted && _session != null) {
      setState(() {
        _session = null;
        _quickSession = null;
      });
    }
  }

  Future<void> _restore() async {
    final values = await Future.wait([_store.read(), _store.installationId()]);
    var session = values[0] as MobileSession?;
    final quickSession = await _store.readPinSession();
    final deviceId = values[1] as String;
    _client.authenticate(session?.token);
    if (session != null) {
      try {
        session = await _client.refreshSession();
        await _store.write(session);
      } catch (error) {
        // Preserve the session during a temporary offline start. A rejected
        // token is cleared so the user is not trapped in a stale shell.
        if (error is DioException && error.response?.statusCode == 401) {
          await _store.clear();
          _client.authenticate(null);
          session = null;
        }
      }
    }
    // A configured quick PIN is the re-entry gate after a full app restart.
    // Preserve the refreshed session as the quick-access profile, but never
    // expose the authenticated shell before the PIN is entered again.
    if (session != null && await _store.hasQuickPin()) {
      await _store.savePinSession(session);
      session = null;
      _client.authenticate(null);
    }
    if (mounted) {
      setState(() {
        _session = session;
        _quickSession = quickSession;
        _deviceId = deviceId;
        _restoring = false;
      });
    }
  }

  Future<void> _login(MobileSession session) async {
    await _store.write(session);
    _client.authenticate(session.token);
    if (mounted && !await _store.hasQuickPin()) {
      final pin = await showDialog<String>(
        context: _navigatorKey.currentContext!,
        barrierDismissible: false,
        builder: (_) => const _QuickPinDialog(),
      );
      if (pin != null) await _store.saveQuickPin(pin);
    }
    if (mounted) {
      setState(() { _session = session; _quickSession = session; });
    }
  }

  Future<void> _logout() async {
    if (_session != null) await _store.savePinSession(_session!);
    try {
      await _client.logout();
    } catch (_) {
      // La salida local debe funcionar aun cuando no haya señal.
    }
    await _store.clear();
    _client.authenticate(null);
    if (mounted) {
      setState(() => _session = null);
    }
  }

  Future<void> _switchToPasswordLogin() async {
    await _store.saveQuickPin('');
    if (mounted) setState(() => _quickSession = null);
  }

  Future<void> _configurePin() async {
    final pin = await showDialog<String>(
      context: _navigatorKey.currentContext!,
      builder: (_) => const _QuickPinDialog(),
    );
    if (pin != null) {
      await _client.configurePin(pin: pin, device: _deviceId!);
      await _store.saveQuickPin(pin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewTheme = Uri.base.queryParameters['theme'];
    final themeMode = switch (previewTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp(
      title: 'DIM SUM Asistencia',
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildLightAppTheme(),
      darkTheme: buildAppTheme(),
      themeMode: themeMode,
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE'), Locale('es'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: _restoring
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _session == null
          ? LoginPage(client: _client, deviceId: _deviceId!, store: _store, quickSession: _quickSession, onLoggedIn: _login, onSwitchToPassword: _switchToPasswordLogin)
          : HomePage(client: _client, session: _session!, onLogout: _logout, onConfigurePin: _configurePin),
    );
  }
}

class _QuickPinDialog extends StatefulWidget {
  const _QuickPinDialog();

  @override
  State<_QuickPinDialog> createState() => _QuickPinDialogState();
}

class _QuickPinDialogState extends State<_QuickPinDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Configura tu acceso rápido'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      keyboardType: TextInputType.number,
      obscureText: true,
      maxLength: 6,
      decoration: InputDecoration(
        labelText: 'PIN de 6 dígitos',
        errorText: _error,
        counterText: '',
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () {
          final pin = _controller.text.trim();
          if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
            setState(() => _error = 'Ingresa exactamente 6 dígitos.');
            return;
          }
          Navigator.of(context).pop(pin);
        },
        child: const Text('Guardar PIN'),
      ),
    ],
  );
}
