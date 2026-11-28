import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../data/network.dart';
import '../state/auth.dart';
import 'common.dart';

class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandMark(size: 82),
          SizedBox(height: 18),
          _Wordmark(),
          SizedBox(height: 28),
          SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ],
      ),
    ),
  );
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) => Text(
    'Soundify',
    textDirection: TextDirection.ltr,
    style: Theme.of(context).textTheme.headlineMedium
        ?.copyWith(fontWeight: FontWeight.bold, letterSpacing: -.8),
  );
}

class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key});

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  final _pages = PageController();
  int _index = 0;

  static const _slides = [
    (
      Icons.graphic_eq_rounded,
      'موسیقی دلخواهت را پیدا کن',
      'منتخب‌ها و تازه‌های کاتالوگ را مرور کن یا نام خواننده و قطعه را جست‌وجو کن.',
    ),
    (
      Icons.queue_music_rounded,
      'کتابخانه‌ات را بساز',
      'قطعه‌های محبوبت را ذخیره کن و برای حال‌وهوای خودت پلی‌لیست بساز.',
    ),
    (
      Icons.headphones_rounded,
      'با صفحهٔ خاموش هم گوش کن',
      'پخش را از اعلان اندروید و صفحهٔ قفل کنترل کن.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _finish() =>
      runWithMessage(context, context.read<AuthState>().finishOnboarding);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 550),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: Row(
                  children: [
                    const BrandMark(size: 38),
                    const Spacer(),
                    TextButton(
                      onPressed: _finish,
                      child: const Text('رد کردن'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _slides.length,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) {
                    final (icon, title, description) = _slides[index];
                    return LayoutBuilder(
                      builder: (context, constraints) => ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          Container(
                            height: (constraints.maxHeight * .52)
                                .clamp(100, 300)
                                .toDouble(),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF123833), panel],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Icon(icon, size: 76, color: mint),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            title,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            description,
                            style: const TextStyle(color: muted),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _slides.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: index == _index ? 23 : 7,
                          height: 7,
                          margin: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: index == _index ? mint : raised,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _index == _slides.length - 1
                          ? _finish
                          : () => _pages.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                            ),
                      child: Text(
                        _index == _slides.length - 1 ? 'شروع' : 'بعدی',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

enum _Mode { login, register, email, verify, forgot, reset }

class AccountView extends StatefulWidget {
  const AccountView({super.key});

  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _timer = ResendTimer();
  _Mode _mode = _Mode.login;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  String get _address => _email.text.trim();
  bool get _codeStep => _mode == _Mode.verify || _mode == _Mode.reset;
  bool get _passwordStep =>
      _mode == _Mode.login || _mode == _Mode.register || _mode == _Mode.reset;

  void _change(_Mode mode) {
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _error = null;
      _password.clear();
      _code.clear();
      _showPassword = false;
    });
  }

  Future<void> _requestCode({required bool reset}) async {
    final backend = context.read<Backend>();
    try {
      final after = await backend.requestCode(_address, reset: reset);
      if (!mounted) return;
      if (!_codeStep) _change(reset ? _Mode.reset : _Mode.verify);
      _timer.start(after);
    } on ApiFailure catch (error) {
      if (mounted && error.status == 429) {
        if (!_codeStep) _change(reset ? _Mode.reset : _Mode.verify);
        _timer.start(error.retryAfter ?? 60);
      }
      rethrow;
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final backend = context.read<Backend>();
    final auth = context.read<AuthState>();
    await _perform(() async {
      switch (_mode) {
        case _Mode.login:
          await auth.signIn(_address, _password.text);
        case _Mode.register:
          await backend.register(
            _address,
            _username.text.trim(),
            _password.text,
          );
          if (!mounted) return;
          _change(_Mode.verify);
          _timer.start(60);
        case _Mode.email:
          await _requestCode(reset: false);
        case _Mode.verify:
          await backend.verify(_address, _normalizedCode(_code.text));
          if (!mounted) return;
          _change(_Mode.login);
          showMessage(context, 'ایمیل تأیید شد. اکنون با رمز وارد شوید.');
        case _Mode.forgot:
          await _requestCode(reset: true);
        case _Mode.reset:
          await backend.resetPassword(
            _address,
            _normalizedCode(_code.text),
            _password.text,
          );
          if (!mounted) return;
          _change(_Mode.login);
          showMessage(context, 'رمز جدید ذخیره شد.');
      }
    });
  }

  String _normalizedCode(String code) {
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      code = code.replaceAll(persian[i], '$i').replaceAll(arabic[i], '$i');
    }
    return code;
  }

  @override
  void dispose() {
    _email.dispose();
    _username.dispose();
    _password.dispose();
    _code.dispose();
    _timer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_mode) {
      _Mode.login => 'ورود به حساب',
      _Mode.register => 'ساخت حساب',
      _Mode.email => 'دریافت کد تأیید',
      _Mode.verify => 'تأیید ایمیل',
      _Mode.forgot => 'بازیابی رمز عبور',
      _Mode.reset => 'انتخاب رمز جدید',
    };
    final button = switch (_mode) {
      _Mode.login => 'ورود',
      _Mode.register => 'ثبت‌نام',
      _Mode.email || _Mode.forgot => 'ارسال کد',
      _Mode.verify => 'تأیید کد',
      _Mode.reset => 'ذخیره رمز جدید',
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: AutofillGroup(
              child: Form(
                key: _form,
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(26),
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _mode == _Mode.login
                          ? const BrandMark(size: 62)
                          : IconButton(
                              tooltip: 'بازگشت به ورود',
                              onPressed: _busy
                                  ? null
                                  : () => _change(_Mode.login),
                              icon: const Icon(Icons.arrow_back),
                            ),
                    ),
                    const SizedBox(height: 18),
                    const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _Wordmark(),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 22),
                    if (_codeStep) ...[
                      const Text(
                        'کد شش‌رقمی ارسال‌شده به این ایمیل را وارد کنید.',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _address,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: mint),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('code'),
                        controller: _code,
                        enabled: !_busy,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp('[0-9۰-۹٠-٩]'),
                          ),
                          LengthLimitingTextInputFormatter(6),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'کد تأیید',
                        ),
                        validator: (value) =>
                            value?.length == 6 ? null : 'کد شش‌رقمی وارد کنید.',
                        onFieldSubmitted: (_) => _submit(),
                      ),
                    ] else ...[
                      TextFormField(
                        key: const ValueKey('email'),
                        controller: _email,
                        enabled: !_busy,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        decoration: const InputDecoration(labelText: 'ایمیل'),
                        validator: (value) =>
                            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(value?.trim() ?? '')
                            ? null
                            : 'ایمیل معتبر وارد کنید.',
                        onFieldSubmitted: !_passwordStep
                            ? (_) => _submit()
                            : null,
                        textInputAction: _passwordStep
                            ? TextInputAction.next
                            : TextInputAction.done,
                      ),
                      if (_mode == _Mode.register) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _username,
                          enabled: !_busy,
                          textDirection: TextDirection.ltr,
                          autofillHints: const [AutofillHints.newUsername],
                          decoration: const InputDecoration(
                            labelText: 'نام کاربری',
                          ),
                          validator: (value) => (value?.trim().isEmpty ?? true)
                              ? 'نام کاربری را وارد کنید.'
                              : null,
                          textInputAction: TextInputAction.next,
                        ),
                      ],
                    ],
                    if (_passwordStep) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        key: ValueKey(_mode),
                        controller: _password,
                        enabled: !_busy,
                        textDirection: TextDirection.ltr,
                        obscureText: !_showPassword,
                        enableSuggestions: false,
                        autocorrect: false,
                        autofillHints: [
                          _mode == _Mode.login
                              ? AutofillHints.password
                              : AutofillHints.newPassword,
                        ],
                        decoration: InputDecoration(
                          labelText: _mode == _Mode.reset
                              ? 'رمز جدید'
                              : 'رمز عبور',
                          suffixIcon: IconButton(
                            tooltip: _showPassword
                                ? 'پنهان کردن رمز'
                                : 'نمایش رمز',
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                        validator: (value) => (value?.length ?? 0) >= 8
                            ? null
                            : 'رمز باید دست‌کم ۸ نویسه داشته باشد.',
                        onFieldSubmitted: (_) => _submit(),
                      ),
                    ],
                    if (_error case final String error) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 19,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(button),
                    ),
                    if (_codeStep)
                      ListenableBuilder(
                        listenable: _timer,
                        builder: (context, _) => TextButton(
                          onPressed: _busy || _timer.seconds > 0
                              ? null
                              : () => _perform(
                                  () =>
                                      _requestCode(reset: _mode == _Mode.reset),
                                ),
                          child: Text(
                            _timer.seconds > 0
                                ? 'ارسال مجدد تا ${_timer.seconds} ثانیه'
                                : 'ارسال دوبارهٔ کد',
                          ),
                        ),
                      ),
                    if (_mode == _Mode.login)
                      Wrap(
                        spacing: 10,
                        children: [
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _change(_Mode.register),
                            child: const Text('ساخت حساب'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _change(_Mode.email),
                            child: const Text('تأیید ایمیل با کد'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _change(_Mode.forgot),
                            child: const Text('رمز را فراموش کرده‌ام'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class UnlockView extends StatefulWidget {
  const UnlockView({super.key});

  @override
  State<UnlockView> createState() => _UnlockViewState();
}

class _UnlockViewState extends State<UnlockView> {
  bool _busy = false;

  Future<void> _unlock() async {
    setState(() => _busy = true);
    await runWithMessage(context, context.read<AuthState>().unlock);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(size: 72),
              const SizedBox(height: 18),
              Text(
                'باز کردن نشست',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _unlock,
                icon: const Icon(Icons.fingerprint),
                label: const Text('ورود با اثر انگشت یا چهره'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => runWithMessage(
                        context,
                        context.read<AuthState>().signOut,
                      ),
                child: const Text('ورود دوباره با رمز'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
