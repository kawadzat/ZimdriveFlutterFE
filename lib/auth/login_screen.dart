import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/app_config.dart';
import 'auth_api.dart';
import 'auth_store.dart';
import 'network_guard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.initialAsDriver = false,
    this.initialAsSysadmin = false,
  });

  final bool initialAsDriver;
  final bool initialAsSysadmin;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = true;
  late bool _asDriver;

  @override
  void initState() {
    super.initState();
    _asDriver = widget.initialAsSysadmin ? false : widget.initialAsDriver;
  }
  bool _submitting = false;
  final _networkGuard = NetworkGuard();

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    if (!await _networkGuard.ensureOnline(context)) return;

    setState(() => _submitting = true);
    var didNavigate = false;
    try {
      const baseUrl = apiBaseUrl;
      final api = AuthApi(baseUrl: baseUrl);
      final result = await api.login(
        email: _identifierController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      final role = (result.role ?? '').toUpperCase().replaceAll('ROLE_', '');
      final isSysadmin = role == 'SYSADMIN' || role == 'ADMIN';
      final isDriverFromBackend = role == 'DRIVER';
      final isPassengerFromBackend = role == 'PASSENGER';

      AuthStore.instance.setAuth(token: result.token, userId: result.userId);

      if (!mounted) return;

      // Decide dashboard: backend role wins when present; otherwise use user's switch (_asDriver)
      final String route;
      if (isSysadmin) {
        route = '/sysadmin';
      } else if (isPassengerFromBackend || !_asDriver) {
        route = '/passenger'; // Backend says passenger, or user chose "Sign in as passenger"
      } else {
        route = '/driver';
      }

      context.go(route);
      didNavigate = true;
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'OK',
            onPressed: () {},
          ),
        ),
      );
    } finally {
      if (mounted && !didNavigate) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        elevation: 0,
        title: const Text('Sign in'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome back',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Sign in to continue to ZimDrive.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 24),
              Card(
                elevation: 0,
                color: colorScheme.surfaceVariant.withOpacity(0.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _identifierController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Phone or email',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter your phone or email';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.length < 6) {
                              return 'Use at least 6 characters';
                            }
                            return null;
                          },
                          onFieldSubmitted: (_) => _login(),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,
                              onChanged: (value) {
                                setState(() {
                                  _rememberMe = value ?? true;
                                });
                              },
                            ),
                            const Text('Remember me'),
                            const Spacer(),
                            TextButton(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Forgot password tapped'),
                                  ),
                                );
                              },
                              child: const Text('Forgot password?'),
                            ),
                          ],
                        ),
                        if (!widget.initialAsSysadmin) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Switch(
                                value: _asDriver,
                                onChanged: (value) =>
                                    setState(() => _asDriver = value),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _asDriver
                                      ? 'Sign in as driver'
                                      : 'Sign in as passenger',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ] else
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Sign in as Sysadmin',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _submitting ? null : _login,
                            child: Text(_submitting ? 'Signing in...' : 'Sign in'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("Don't have an account?"),
                  TextButton(
                    onPressed: () => context.go('/signup', extra: {'asDriver': _asDriver}),
                    child: const Text('Sign up'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

