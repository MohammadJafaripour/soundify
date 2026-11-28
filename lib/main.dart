import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/backend.dart';
import 'data/network.dart';
import 'state/auth.dart';
import 'state/library.dart';
import 'state/player.dart';
import 'ui/account.dart';
import 'ui/common.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'ir.mohammadjafaripour.soundify.playback',
    androidNotificationChannelName: 'پخش موسیقی Soundify',
    androidNotificationIcon: 'drawable/soundify_notification',
    androidNotificationOngoing: true,
    androidStopForegroundOnPause: false,
    artDownscaleWidth: 512,
    artDownscaleHeight: 512,
  );
  final audioSession = await AudioSession.instance;
  await audioSession.configure(const AudioSessionConfiguration.music());

  final http = createHttpClient();
  final authHttp = createHttpClient();
  final session = Session(SecureTokenVault(), authHttp);
  http.interceptors.add(SessionInterceptor(http, session));
  final backend = Backend(http, authHttp);

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: backend),
        ChangeNotifierProvider(create: (_) => Playback()),
        ChangeNotifierProvider(
          create: (_) =>
              AuthState(backend, session, SharedPreferencesAsync())
                ..initialize(),
        ),
      ],
      child: const SoundifyApp(),
    ),
  );
}

class SoundifyApp extends StatelessWidget {
  const SoundifyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Soundify',
    debugShowCheckedModeBanner: false,
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: soundifyTheme(),
    home: const _AppGate(),
  );
}

class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  late AuthState _auth;
  Playback? _activePlayback;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthState>();
    _auth.addListener(_stageChanged);
  }

  void _stageChanged() {
    final playback = _activePlayback;
    if (_auth.stage != AppStage.signedIn && playback != null) {
      _activePlayback = null;
      unawaited(playback.stop().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_stageChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    switch (auth.stage) {
      case AppStage.starting:
        return const SplashView();
      case AppStage.startupError:
        return Scaffold(
          body: Center(
            child: MessagePanel(
              icon: Icons.lock_outline,
              title: 'باز کردن نشست ممکن نشد.',
              action: auth.initialize,
            ),
          ),
        );
      case AppStage.onboarding:
        return const OnboardingView();
      case AppStage.signedOut:
        return const AccountView();
      case AppStage.locked:
        return const UnlockView();
      case AppStage.signedIn:
        _activePlayback = context.read<Playback>();
        return Provider(
          create: (context) => MusicLibrary(context.read<Backend>()),
          dispose: (_, library) => library.dispose(),
          child: Navigator(
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => const MusicShell()),
          ),
        );
    }
  }
}
