import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/backend.dart';
import '../data/network.dart';

enum AppStage {
  starting,
  onboarding,
  signedOut,
  locked,
  signedIn,
  startupError,
}

class AuthState extends ChangeNotifier {
  AuthState(this.backend, this.session, this.preferences)
    : _biometrics = LocalAuthentication() {
    session.addListener(_sessionChanged);
  }

  final Backend backend;
  final Session session;
  final SharedPreferencesAsync preferences;
  final LocalAuthentication _biometrics;

  static const _seenIntro = 'intro_seen';
  static const _biometricsEnabled = 'biometrics_enabled';

  AppStage stage = AppStage.starting;
  bool biometricEnabled = false;

  Future<void> initialize() async {
    _setStage(AppStage.starting);
    try {
      await session.restore();
      biometricEnabled = await preferences.getBool(_biometricsEnabled) ?? false;
      final seenIntro = await preferences.getBool(_seenIntro) ?? false;
      _setStage(seenIntro ? _stageForSession : AppStage.onboarding);
    } catch (_) {
      _setStage(AppStage.startupError);
    }
  }

  AppStage get _stageForSession => session.tokens == null
      ? AppStage.signedOut
      : biometricEnabled
      ? AppStage.locked
      : AppStage.signedIn;

  Future<void> finishOnboarding() async {
    await preferences.setBool(_seenIntro, true);
    _setStage(_stageForSession);
  }

  Future<void> signIn(String email, String password) async {
    await _saveBiometric(false);
    await session.open(await backend.login(email, password));
    _setStage(AppStage.signedIn);
  }

  Future<void> enableBiometric(bool enabled) async {
    if (enabled &&
        !await _authenticate('ورود با اثر انگشت یا چهره را فعال کنید.')) {
      return;
    }
    await _saveBiometric(enabled);
    notifyListeners();
  }

  Future<void> unlock() async {
    if (await _authenticate('هویت خود را برای ورود به Soundify تأیید کنید.') &&
        stage == AppStage.locked &&
        session.tokens != null) {
      _setStage(AppStage.signedIn);
    }
  }

  Future<bool> _authenticate(String reason) async {
    try {
      if (!await _biometrics.canCheckBiometrics ||
          (await _biometrics.getAvailableBiometrics()).isEmpty) {
        throw const ApiFailure(
          'در تنظیمات گوشی یک اثر انگشت یا چهره ثبت کنید.',
        );
      }
      return await _biometrics.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (error) {
      if (error.code == LocalAuthExceptionCode.userCanceled ||
          error.code == LocalAuthExceptionCode.systemCanceled) {
        return false;
      }
      throw const ApiFailure('بیومتریک در دسترس نیست. دوباره تلاش کنید.');
    }
  }

  Future<void> signOut() async {
    final tokens = session.tokens;
    await session.clear();
    await _saveBiometric(false);
    if (tokens != null) {
      try {
        await backend.logout(tokens);
      } on ApiFailure {
        // Local credentials have already been removed.
      }
    }
  }

  Future<void> _saveBiometric(bool enabled) async {
    await preferences.setBool(_biometricsEnabled, enabled);
    biometricEnabled = enabled;
  }

  void _sessionChanged() {
    if (session.tokens == null && stage != AppStage.onboarding) {
      _setStage(AppStage.signedOut);
    }
  }

  void _setStage(AppStage next) {
    stage = next;
    notifyListeners();
  }

  @override
  void dispose() {
    session.removeListener(_sessionChanged);
    super.dispose();
  }
}

class ResendTimer extends ChangeNotifier {
  ResendTimer({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  DateTime? _until;
  Timer? _timer;

  int get seconds {
    final milliseconds = _until?.difference(_now()).inMilliseconds ?? 0;
    return milliseconds <= 0 ? 0 : (milliseconds / 1000).ceil();
  }

  void start(int duration) {
    _timer?.cancel();
    _until = _now().add(Duration(seconds: duration));
    if (seconds > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (seconds == 0) timer.cancel();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class DeviceStatus {
  const DeviceStatus({required this.emulator, required this.rootSignals});
  final bool emulator;
  final bool rootSignals;

  static Future<DeviceStatus> read() async {
    const channel = MethodChannel('ir.mohammadjafaripour.soundify/device');
    final result = await channel.invokeMapMethod<String, bool>('status');
    if (result == null) throw const ApiFailure('وضعیت دستگاه در دسترس نیست.');
    return DeviceStatus(
      emulator: result['emulator'] ?? false,
      rootSignals: result['rootSignals'] ?? false,
    );
  }
}
