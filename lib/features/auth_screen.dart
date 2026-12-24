import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../app/theme.dart';
import '../core/native_bridge.dart';
import '../core/repository.dart';
import '../shared/components.dart';

const authRedirect = String.fromEnvironment(
  'AUTH_REDIRECT_URL',
  defaultValue: 'com.kang88.carcar://login-callback',
);

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.client,
    required this.onDemo,
    this.startupError,
    this.startupNotice,
    this.onGoogleSignIn,
    this.onAppleSignIn,
    this.createAppleAuth,
    this.hasDemoRecords = false,
  });
  final SupabaseClient? client;

  /// A demo was started before and its records are still on this device.
  final bool hasDemoRecords;
  final Future<void> Function() onDemo;
  final Future<bool> Function()? onGoogleSignIn;
  final Future<AppleCredential?> Function()? onAppleSignIn;
  final GoTrueClient Function()? createAppleAuth;
  final String? startupError, startupNotice;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  // The sign-in the user started; only that button shows progress.
  OAuthProvider? _signingIn;
  bool get _busy => _signingIn != null;
  String? _error, _notice;
  int _authVersion = 0;
  StreamSubscription<AuthState>? _authSubscription;

  void _watchAuth() {
    if (widget.createAppleAuth == null) return;
    _authSubscription = widget.client?.auth.onAuthStateChange.listen(
      (_) => _authVersion++,
      onError: (Object _) => _authVersion++,
    );
  }

  @override
  void initState() {
    super.initState();
    _watchAuth();
  }

  @override
  void didUpdateWidget(covariant AuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.client, widget.client)) {
      _authVersion++;
      _signingIn = null;
      unawaited(_authSubscription?.cancel());
      _watchAuth();
    }
  }

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }

  Future<void> _apple() async {
    final client = widget.client;
    if (_busy || client == null || client.auth.currentUser != null) return;
    setState(() {
      _signingIn = OAuthProvider.apple;
      _error = null;
      _notice = null;
    });
    final authVersion = _authVersion;
    GoTrueClient? exchange;
    try {
      final credential =
          await (widget.onAppleSignIn?.call() ??
              NativeBridge.signInWithApple());
      if (credential == null ||
          !mounted ||
          !identical(client, widget.client) ||
          authVersion != _authVersion ||
          client.auth.currentUser != null) {
        return;
      }
      final factory = widget.createAppleAuth;
      if (factory == null) throw const AppException('Apple 로그인 설정을 확인해 주세요.');
      exchange = factory();
      final response = await exchange.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: credential.identityToken,
        nonce: credential.rawNonce,
      );
      if (!mounted ||
          !identical(client, widget.client) ||
          authVersion != _authVersion ||
          client.auth.currentUser != null) {
        return;
      }
      final session = response.session;
      if (session == null ||
          response.user?.id != session.user.id ||
          session.refreshToken == null ||
          session.refreshToken!.isEmpty ||
          session.expiresAt == null ||
          session.expiresAt! <=
              DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60) {
        throw const AppException('Apple 로그인을 확인하지 못했어요. 다시 시도해 주세요.');
      }
      // Kept in memory only, as a first name for an account without a profile.
      rememberAppleName(session.user.id, credential.fullName);
      // For a fresh session recoverSession applies synchronously before its
      // first await. Never feed it an expired token that could trigger refresh.
      await client.auth.recoverSession(jsonEncode(session.toJson()));
      // The shared auth listener opens the signed-in app. Existing profile names
      // stay user-controlled; a missing Apple name never overwrites them.
    } on Object catch (error) {
      if (mounted && identical(client, widget.client)) {
        setState(() => _error = friendlyError(error));
      }
    } finally {
      exchange?.dispose();
      if (mounted && identical(client, widget.client)) {
        setState(() => _signingIn = null);
      }
    }
  }

  Future<void> _google() async {
    if (_busy || widget.client == null) return;
    setState(() {
      _signingIn = OAuthProvider.google;
      _error = null;
      _notice = null;
    });
    try {
      final launched =
          await (widget.onGoogleSignIn?.call() ??
              widget.client!.auth.signInWithOAuth(
                OAuthProvider.google,
                redirectTo: kIsWeb ? Uri.base.origin : authRedirect,
                scopes: 'openid email profile',
                queryParams: {'prompt': 'select_account'},
                authScreenLaunchMode: LaunchMode.externalApplication,
              ));
      if (!launched) {
        throw const AppException('Google 로그인 창을 열지 못했어요. 다시 시도해 주세요.');
      }
      if (mounted) {
        setState(
          () => _notice = 'Google에서 로그인하면 주디로 돌아와요. 취소했다면 다시 시작할 수 있어요.',
        );
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    } finally {
      if (mounted) setState(() => _signingIn = null);
    }
  }

  Future<void> _demo() async {
    setState(() {
      _error = null;
      _notice = null;
    });
    try {
      await widget.onDemo();
    } on Object catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: constraints.maxWidth < 600 ? 24 : 48,
              vertical: 32,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: constraints.maxWidth > 850
                  ? Row(
                      children: [
                        Expanded(child: _intro()),
                        const SizedBox(width: 90),
                        Expanded(child: _formPanel()),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _intro(),
                        const SizedBox(height: 24),
                        _formPanel(),
                      ],
                    ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Stops growing early, so large text still finds a way to sign in.
  Widget _intro() => MediaQuery.withClampedTextScaling(
    maxScaleFactor: headlineMaxTextScale,
    child: LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Brand(large: true),
          const SizedBox(height: 24),
          // Shrinks instead of breaking inside a word.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '우리 차,\n어디에 주차했더라?',
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                fontSize: constraints.maxWidth < 312 ? 28 : 36,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const KeepAllText(
            '한 번 기록하면, 온 가족이 알아요.',
            style: TextStyle(color: Palette.muted, fontSize: 16, height: 1.7),
          ),
          const SizedBox(height: 18),
          // The same sign the home screen shows after the first record.
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: const ColoredBox(
              color: Palette.ink,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(22, 10, 22, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'B2 C24',
                          style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            letterSpacing: -1.4,
                            color: Colors.white,
                          ),
                        ),
                        DefaultTextStyle(
                          style: TextStyle(
                            fontFamily: 'NotoSansKR',
                            fontSize: 13,
                            height: 1.5,
                            color: Palette.onInkMuted,
                          ),
                          child: Wrap(
                            spacing: 8,
                            children: [
                              Text('예시'),
                              Text('오늘 18:40'),
                              Text('엄마님 기록'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(22, 0, 22, 10),
                    child: HazardStripe(height: 5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget _formPanel() => Surface(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.client == null) ...[
          Text('주디를 먼저 만나보세요', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const KeepAllText(
            '가입 없이 화면과 주차 기록을 체험할 수 있어요.',
            style: TextStyle(color: Palette.muted, height: 1.6),
          ),
          const SizedBox(height: 22),
        ],
        if (widget.startupError != null)
          StatusNotice(widget.startupError!, error: true),
        if (widget.startupNotice != null) StatusNotice(widget.startupNotice!),
        if (_error != null) StatusNotice(_error!, error: true),
        if (_notice != null) StatusNotice(_notice!),
        if (widget.client != null) ...[
          if (NativeBridge.supportsAppleSignIn) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _apple,
              icon: _signingIn == OAuthProvider.apple
                  ? _progress
                  : const Icon(Icons.apple, size: 24),
              // Shrinks instead of wrapping on a narrow screen with large text.
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Apple로 계속하기'),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 56),
              ),
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : _google,
            icon: _signingIn == OAuthProvider.google
                ? _progress
                : Image.asset(
                    'assets/brand/google-g.png',
                    width: 20,
                    height: 20,
                  ),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Google로 계속하기'),
            ),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _busy ? null : _demo,
            child: Text(widget.hasDemoRecords ? '이어서 체험하기' : '가입 없이 먼저 둘러보기'),
          ),
        ] else ...[
          BusyButton(
            label: widget.hasDemoRecords ? '이어서 체험하기' : '체험 시작하기',
            icon: Icons.arrow_forward_rounded,
            onPressed: _demo,
          ),
          const SizedBox(height: 12),
          const KeepAllText(
            '체험 기록은 이 기기에만 저장돼요.\n실제 가족 공유는 로그인 후 사용할 수 있어요.',
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
        ],
      ],
    ),
  );
}

const _progress = SizedBox(
  width: 20,
  height: 20,
  child: CircularProgressIndicator(strokeWidth: 2),
);

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({
    super.key,
    required this.client,
    required this.onComplete,
    required this.onCancel,
  });
  final SupabaseClient client;
  final Future<void> Function() onComplete, onCancel;

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController(),
      _confirmation = TextEditingController();
  late final String? _userId;
  bool _busy = false, _obscure = true, _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _userId = widget.client.auth.currentUser?.id;
  }

  Future<void> _save() async {
    if (_busy || (!_changed && !_form.currentState!.validate())) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!_changed) {
        if (_userId == null || widget.client.auth.currentUser?.id != _userId) {
          throw const AppException('재설정 링크가 만료되었어요. 새 링크를 요청해 주세요.');
        }
        final result = await widget.client.auth.updateUser(
          UserAttributes(password: _password.text),
        );
        if (result.user?.id != _userId) {
          throw const AppException('비밀번호 변경을 확인하지 못했어요. 다시 시도해 주세요.');
        }
        _changed = true;
      }
      if (!mounted) return;
      _password.clear();
      _confirmation.clear();
      await widget.onComplete();
    } on Object catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onCancel();
    } on Object catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Surface(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Brand(),
                      const SizedBox(height: 28),
                      Text(
                        '새 비밀번호',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const KeepAllText('앞으로 로그인할 때 사용할 비밀번호를 정해 주세요.'),
                      const SizedBox(height: 24),
                      if (_error != null) StatusNotice(_error!, error: true),
                      if (_changed)
                        const StatusNotice('비밀번호를 변경했어요. 로그인 화면으로 돌아가 주세요.')
                      else ...[
                        TextFormField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: _obscure,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: InputDecoration(
                            labelText: '새 비밀번호',
                            helperText: '8자 이상으로 입력해 주세요.',
                            suffixIcon: IconButton(
                              tooltip: _obscure ? '비밀번호 표시' : '비밀번호 숨기기',
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (value) =>
                              value == null || value.length < 8
                              ? '비밀번호를 8자 이상 입력해 주세요.'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmation,
                          enabled: !_busy,
                          obscureText: _obscure,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: const InputDecoration(
                            labelText: '새 비밀번호 확인',
                          ),
                          validator: (value) =>
                              value != _password.text ||
                                  value == null ||
                                  value.isEmpty
                              ? '두 비밀번호가 같아야 해요.'
                              : null,
                          onFieldSubmitted: (_) => _save(),
                        ),
                      ],
                      const SizedBox(height: 24),
                      BusyButton(
                        label: _changed ? '로그인으로 돌아가기' : '비밀번호 변경',
                        onPressed: _save,
                        busy: _busy,
                      ),
                      if (!_changed)
                        TextButton(
                          onPressed: _busy ? null : _cancel,
                          child: const Text('취소하고 로그인으로 돌아가기'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
