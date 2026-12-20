import 'package:flutter/material.dart';

import '../../core/api/mobile_api_client.dart';
import '../../core/auth/mobile_session.dart';
import '../../core/auth/session_store.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/atmospheric_background.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.client,
    required this.deviceId,
    required this.onLoggedIn,
    required this.store,
    required this.onSwitchToPassword,
    this.quickSession,
  });

  final MobileApiClient client;
  final String deviceId;
  final ValueChanged<MobileSession> onLoggedIn;
  final SessionStore store;
  final VoidCallback onSwitchToPassword;
  final MobileSession? quickSession;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String _quickPin = '';
  bool _showQuickPin = false;
  bool _quickPinError = false;

  Future<void> _submitQuickPin() async {
    final saved = await widget.store.readQuickPin();
    if (saved == null) return;
    if (_quickPin != saved) {
      setState(() { _quickPin = ''; _quickPinError = true; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN incorrecto.')));
      Future<void>.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) setState(() => _quickPinError = false);
      });
      return;
    }
    try {
    final session = await widget.client.loginWithPin(pin: _quickPin, email: widget.quickSession?.email ?? '');
      widget.onLoggedIn(session);
    } catch (_) {
      if (mounted) {
        setState(() {
          _quickPin = '';
          _quickPinError = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo iniciar sesión con este PIN. Ingresa con correo y contraseña.')));
        Future<void>.delayed(const Duration(milliseconds: 1200), () {
          if (mounted) setState(() => _quickPinError = false);
        });
      }
    }
  }

  Future<void> _pinLogin() async {
    final stored = await widget.store.readPinSession();
    if (stored == null || !mounted) return;
    final pin = TextEditingController();
    final entered = await showDialog<String>(context: context, builder: (_) => AlertDialog(
      title: const Text('Ingresar con PIN'),
      content: TextField(controller: pin, autofocus: true, obscureText: true,
        keyboardType: TextInputType.number, maxLength: 6,
        decoration: const InputDecoration(labelText: 'PIN de 6 dígitos', counterText: '')),
      actions: [FilledButton(onPressed: () => Navigator.pop(context, pin.text), child: const Text('Continuar'))],
    ));
    pin.dispose();
    if (entered == null) return;
    final saved = await widget.store.readQuickPin();
    if (entered != saved) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN incorrecto.'))); return; }
    widget.client.authenticate(stored.token);
    widget.onLoggedIn(stored);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      final session = await widget.client.login(
        email: _email.text.trim(),
        password: _password.text,
        device: widget.deviceId,
      );
      widget.onLoggedIn(session);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(MobileApiClient.messageFor(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _quickAccess(BuildContext context) {
    final theme = Theme.of(context);
    final pageBackground = theme.scaffoldBackgroundColor;
    final dark = pageBackground.computeLuminance() < .25;
    final foreground = dark ? Colors.white : Theme.of(context).colorScheme.onSurface;
    final secondary = dark ? const Color(0xFFB8C7DB) : Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
    backgroundColor: pageBackground,
    body: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(28, 42, 28, 24), child: Column(
      children: [
        CircleAvatar(
          radius: 42,
          backgroundColor: AppColors.accentBlue.withValues(alpha: .18),
          child: Text(
            widget.quickSession!.name.trim().split(RegExp(r'\\s+')).map((part) => part[0]).take(2).join().toUpperCase(),
            style: TextStyle(color: AppColors.accentBlue, fontSize: 24, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Ingresa tu clave',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -.2,
            color: foreground,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.quickSession!.name,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w400,
            color: secondary,
          ),
        ),
        const SizedBox(height: 34),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(6, (i) => Container(
          width: 38, height: 38, margin: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < _quickPin.length ? AppColors.accentBlue.withValues(alpha: .30) : Colors.transparent,
            border: Border.all(color: theme.colorScheme.outline, width: 1.6),
          ),
          child: _showQuickPin && i < _quickPin.length ? Text(_quickPin[i], style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)) : null,
        ))),
        const SizedBox(height: 18),
        IconButton(
          tooltip: _showQuickPin ? 'Ocultar PIN' : 'Mostrar PIN',
          onPressed: () => setState(() => _showQuickPin = !_showQuickPin),
          icon: Icon(_showQuickPin ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: secondary, size: 28),
        ),
        AnimatedOpacity(
          opacity: _quickPinError ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Text('PIN incorrecto', style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 30),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: secondary),
          onPressed: widget.onSwitchToPassword,
          child: Text('No soy ${widget.quickSession!.name.split(' ').first}'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: foreground),
          onPressed: widget.onSwitchToPassword,
          child: const Text('Olvidé mi PIN'),
        ),
        const SizedBox(height: 12),
        Expanded(child: GridView.count(crossAxisCount: 3, mainAxisSpacing: 18, crossAxisSpacing: 28, childAspectRatio: 1.45,
          physics: const NeverScrollableScrollPhysics(), children: [
            ...List.generate(9, (i) => _pinKey(context, '${i + 1}')),
            const SizedBox.shrink(), _pinKey(context, '0'), _pinKey(context, '⌫'),
          ])),
      ],
    ))),
    );
  }

  Widget _pinKey(BuildContext context, String value) => InkWell(
    borderRadius: BorderRadius.circular(40),
    onTap: () {
      if (value == '⌫') { if (_quickPin.isNotEmpty) setState(() => _quickPin = _quickPin.substring(0, _quickPin.length - 1)); return; }
      if (_quickPin.length >= 6) return;
      setState(() => _quickPin += value);
      if (_quickPin.length == 6) _submitQuickPin();
    },
    child: Center(child: Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: Theme.of(context).scaffoldBackgroundColor.computeLuminance() < .25 ? Colors.white : Theme.of(context).colorScheme.onSurface,
    ))),
  );

  @override
  Widget build(BuildContext context) => widget.quickSession != null
      ? _quickAccess(context)
      : Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: AtmosphericBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.accentBlue.withValues(alpha: .16),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x120F2742),
                              blurRadius: 22,
                              offset: Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/branding/dim_sum_express_logo.png',
                          height: 64,
                          semanticLabel: 'DIM SUM EXPRESS',
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Text(
                      'Bienvenido',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.4,
                          ),
                    ),
                    const SizedBox(height: 26),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Correo',
                        prefixIcon: Icon(Icons.alternate_email_rounded),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        final valid = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(email);
                        return valid ? null : 'Ingresa un correo válido.';
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Mostrar contraseña'
                              : 'Ocultar contraseña',
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        final password = value ?? '';
                        if (password.isEmpty) return 'Ingresa tu contraseña.';
                        if (password.length < 6) {
                          return 'La contraseña debe tener al menos 6 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 28),
                    TextButton(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Restablecer contraseña'),
                          content: const Text('Para este procedimiento, contáctate con el área de TI.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Entendido')),
                          ],
                        ),
                      ),
                      child: const Text('¿Olvidaste tu contraseña?'),
                    ),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(17),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        child: _loading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(),
                              )
                            : const Text('Ingresar'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(onPressed: _loading ? null : _pinLogin, child: const Text('Ingresar con PIN')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
