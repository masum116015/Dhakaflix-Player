import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/download_manager.dart';
import 'home_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  static const Duration _idleTimeout = Duration(minutes: 15);

  bool _checking = true;
  SubscriptionStatus? _status;
  DateTime? _pausedAt;
  String? _sessionMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (AuthService.currentUser == null) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (!AuthService.isVideoPlaying &&
          !DownloadManager.instance.hasActiveDownloads) {
        _pausedAt ??= DateTime.now();
      }
    } else if (state == AppLifecycleState.resumed) {
      final paused = _pausedAt;
      _pausedAt = null;
      if (paused != null &&
          !AuthService.isVideoPlaying &&
          !DownloadManager.instance.hasActiveDownloads &&
          DateTime.now().difference(paused) >= _idleTimeout) {
        _autoLogout();
      }
    }
  }

  Future<void> _autoLogout() async {
    await AuthService.signOut();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _status = null;
      _checking = false;
      _sessionMessage = 'Session expired. Please sign in again.';
    });
  }

  Future<void> _check({bool clearMessage = false}) async {
    setState(() {
      _checking = true;
      if (clearMessage) _sessionMessage = null;
    });
    if (AuthService.currentUser == null) {
      setState(() {
        _status = null;
        _checking = false;
      });
      return;
    }
    try {
      final st = await AuthService.verifySubscription();
      if (!mounted) return;
      setState(() {
        _status = st;
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = SubscriptionStatus(
          allowed: false,
          email: AuthService.currentUser?.email,
          message: 'Could not verify subscription. Check internet & retry.',
        );
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (AuthService.currentUser == null) {
      return LoginScreen(
        infoMessage: _sessionMessage,
        onAuthenticated: () => _check(clearMessage: true),
      );
    }

    if (_status != null && _status!.allowed) {
      return HomeScreen(
        userEmail: _status!.email,
        expireDate: _status!.expireDate,
        onSignedOut: () => _check(clearMessage: true),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 56, color: Colors.orange),
                const SizedBox(height: 16),
                const Text(
                  'Subscription Required',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (_status?.email != null)
                  Text(
                    _status!.email!,
                    style: const TextStyle(color: Colors.grey),
                  ),
                const SizedBox(height: 12),
                Text(
                  _status?.message ?? 'Your subscription is not active.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _check,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Check Again'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    await AuthService.signOut();
                    _check(clearMessage: true);
                  },
                  child: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;
  final String? infoMessage;

  const LoginScreen({
    super.key,
    required this.onAuthenticated,
    this.infoMessage,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _rememberMe = true;
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    try {
      final saved = await AuthService.loadSavedCredentials();
      if (!mounted) return;
      setState(() {
        _rememberMe = saved.remember;
        if (saved.email.isNotEmpty) _emailCtrl.text = saved.email;
        if (saved.password.isNotEmpty) _passCtrl.text = saved.password;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.length < 6) {
      setState(() => _error = 'Enter a valid email and password (6+ chars).');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (_isSignUp) {
        await AuthService.signUp(email, pass);
      } else {
        await AuthService.signIn(email, pass);
      }
      if (_rememberMe) {
        await AuthService.saveCredentials(email, pass);
      } else {
        await AuthService.clearCredentials();
      }
      widget.onAuthenticated();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message ?? 'Authentication failed.';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error: $e';
        _loading = false;
      });
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email first to reset password.');
      return;
    }
    try {
      await AuthService.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password reset email sent!')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not send reset email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.play_circle_filled, size: 64, color: scheme.primary),
                const SizedBox(height: 12),
                const Text(
                  'DhakaFlix',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  _isSignUp ? 'Create your account' : 'Sign in to continue',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                if (widget.infoMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      widget.infoMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.orange),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                CheckboxListTile(
                  value: _rememberMe,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Remember me'),
                  onChanged: _loading
                      ? null
                      : (v) async {
                          final checked = v ?? false;
                          setState(() => _rememberMe = checked);
                          if (!checked) {
                            await AuthService.clearCredentials();
                          }
                        },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_isSignUp ? 'Create Account' : 'Sign In'),
                  ),
                ),
                const SizedBox(height: 8),
                if (!_isSignUp)
                  TextButton(
                    onPressed: _loading ? null : _resetPassword,
                    child: const Text('Forgot Password?'),
                  ),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _isSignUp = !_isSignUp;
                            _error = null;
                          }),
                  child: Text(
                    _isSignUp
                        ? 'Already have an account? Sign In'
                        : 'New user? Create Account',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
