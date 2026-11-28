import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundify/data/backend.dart';
import 'package:soundify/data/models.dart';
import 'package:soundify/data/network.dart';
import 'package:soundify/state/auth.dart';
import 'package:soundify/state/library.dart';

const _old = Tokens(access: 'old-access', refresh: 'old-refresh');
const _fresh = Tokens(access: 'fresh-access', refresh: 'fresh-refresh');

class _MemoryVault implements TokenVault {
  Tokens? saved = _old;

  @override
  Future<Tokens?> read() async => saved;

  @override
  Future<void> write(Tokens? tokens) async => saved = tokens;
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => respond(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object data) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

class _BackendFixture {
  _BackendFixture(FutureOr<ResponseBody> Function(RequestOptions) refresh) {
    public = createHttpClient()..httpClientAdapter = _Adapter(refresh);
    session = Session(vault, public);
    final signed = createHttpClient()
      ..httpClientAdapter = _Adapter((options) {
        requests.add((
          options.path,
          options.headers['Authorization'] as String?,
        ));
        return options.headers['Authorization'] == 'Bearer fresh-access'
            ? _json(200, {'email': 'test@example.com', 'username': 'tester'})
            : _json(401, {
                'error': {'code': 'invalid_token', 'message': 'Expired'},
              });
      });
    signed.interceptors.add(SessionInterceptor(signed, session));
    backend = Backend(signed, public);
  }

  final vault = _MemoryVault();
  final List<(String, String?)> requests = [];
  late final Dio public;
  late final Session session;
  late final Backend backend;
}

Track _track(String id) => Track(
  id: id,
  title: id,
  artist: 'Artist',
  album: 'Album',
  duration: const Duration(minutes: 2),
  stream: null,
);

void main() {
  group('rotating tokens', () {
    test('parallel 401s share one refresh and replay each request', () async {
      final refreshReply = Completer<ResponseBody>();
      final started = Completer<void>();
      var refreshCalls = 0;
      final fixture = _BackendFixture((request) {
        expect(request.path, 'auth/token/refresh');
        expect(request.data, {'refresh': _old.refresh});
        refreshCalls++;
        if (!started.isCompleted) started.complete();
        return refreshReply.future;
      });
      addTearDown(fixture.session.dispose);
      await fixture.session.restore();

      final response = Future.wait([
        fixture.backend.profile(),
        fixture.backend.profile(),
        fixture.backend.profile(),
      ]);
      await started.future;
      refreshReply.complete(_json(200, _fresh.toJson()));
      final profiles = await response;

      expect(profiles.map((item) => item.username), everyElement('tester'));
      expect(refreshCalls, 1);
      expect(
        fixture.requests.where(
          (request) => request.$2 == 'Bearer fresh-access',
        ),
        hasLength(3),
      );
      expect(fixture.session.tokens?.refresh, _fresh.refresh);
      expect(fixture.vault.saved?.refresh, _fresh.refresh);
    });

    test('revoked refresh clears local and persistent credentials', () async {
      final fixture = _BackendFixture(
        (_) => _json(401, {
          'error': {'code': 'invalid_refresh_token'},
        }),
      );
      addTearDown(fixture.session.dispose);
      await fixture.session.restore();

      await expectLater(
        fixture.backend.profile(),
        throwsA(
          isA<ApiFailure>().having((error) => error.status, 'status', 401),
        ),
      );
      expect(fixture.session.tokens, isNull);
      expect(fixture.vault.saved, isNull);
    });

    test('network timeout retains tokens for another attempt', () async {
      var online = false;
      final fixture = _BackendFixture((request) {
        if (online) return _json(200, _fresh.toJson());
        throw DioException(
          requestOptions: request,
          type: DioExceptionType.connectionTimeout,
        );
      });
      addTearDown(fixture.session.dispose);
      await fixture.session.restore();

      await expectLater(fixture.backend.profile(), throwsA(isA<ApiFailure>()));
      expect(fixture.session.tokens, same(_old));
      expect(fixture.vault.saved, same(_old));

      online = true;
      expect((await fixture.backend.profile()).username, 'tester');
    });

    test('a late refresh cannot resurrect a signed-out session', () async {
      final started = Completer<void>();
      final reply = Completer<ResponseBody>();
      final fixture = _BackendFixture((_) {
        started.complete();
        return reply.future;
      });
      addTearDown(fixture.session.dispose);
      await fixture.session.restore();
      final request = expectLater(
        fixture.backend.profile(),
        throwsA(isA<ApiFailure>()),
      );
      await started.future;

      await fixture.session.clear();
      reply.complete(_json(200, _fresh.toJson()));
      await request;
      expect(fixture.session.tokens, isNull);
      expect(fixture.vault.saved, isNull);
      expect(fixture.requests, hasLength(1));
    });
  });

  testWidgets('resend cooldown follows the expiry time', (tester) async {
    var now = DateTime(2026);
    final timer = ResendTimer(now: () => now);
    timer.start(60);
    expect(timer.seconds, 60);
    now = now.add(const Duration(milliseconds: 59200));
    await tester.pump(const Duration(seconds: 59));
    expect(timer.seconds, 1);
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(timer.seconds, 0);
    timer.start(12);
    expect(timer.seconds, 12);
    timer.dispose();
  });

  testWidgets('search debounces and discards obsolete results', (tester) async {
    final requested = <String>[];
    final old = Completer<Page<Track>>();
    final newResult = Completer<Page<Track>>();
    final search = TrackSearch((query, page) {
      requested.add(query);
      return query == 'Ebi' ? old.future : newResult.future;
    });

    search.change('Eb');
    await tester.pump(const Duration(milliseconds: 349));
    expect(requested, isEmpty);
    search.change('Ebi');
    await tester.pump(const Duration(milliseconds: 350));
    expect(requested, ['Ebi']);

    search.change('Shadmehr');
    await tester.pump(const Duration(milliseconds: 350));
    newResult.complete(Page([_track('new')], hasNext: true));
    await tester.pump();
    old.complete(Page([_track('old')], hasNext: false));
    await tester.pump();
    expect(requested, ['Ebi', 'Shadmehr']);
    expect(search.feed.items.single.id, 'new');
    expect(search.feed.hasNext, isTrue);
    search.dispose();
  });

  test('a failed optimistic favorite restores both views', () async {
    final failure = Completer<void>();
    final item = _track('track-1');
    final favorites = Favorites(
      (_, _) => failure.future,
      (_) async => const Page([], hasNext: false),
    );
    addTearDown(favorites.dispose);

    final result = favorites.toggle(item);
    expect(favorites.contains(item), isTrue);
    expect(favorites.items, [item]);
    expect(favorites.pending(item), isTrue);
    final observed = expectLater(result, throwsA(isA<ApiFailure>()));

    failure.completeError(const ApiFailure('offline'));
    await observed;
    expect(favorites.contains(item), isFalse);
    expect(favorites.items, isEmpty);
    expect(favorites.pending(item), isFalse);
  });

  test('favorite membership covers pages beyond the first', () async {
    final later = _track('page-two');
    final favorites = Favorites(
      (_, _) async {},
      (page) async => page == 1
          ? Page([_track('page-one')], hasNext: true)
          : Page([later], hasNext: false),
    );
    addTearDown(favorites.dispose);

    await favorites.sync();
    expect(favorites.items, hasLength(2));
    expect(favorites.contains(later), isTrue);
  });

  test('removing a favorite handles an empty 204', () async {
    final fixture = _BackendFixture((_) => _json(200, _fresh.toJson()));
    addTearDown(fixture.session.dispose);
    await fixture.session.restore();
    final signed = createHttpClient()
      ..httpClientAdapter = _Adapter((request) {
        expect(request.method, 'DELETE');
        expect(request.path, 'favorites/track-1');
        return ResponseBody.fromString('', 204);
      });
    signed.interceptors.add(SessionInterceptor(signed, fixture.session));
    await Backend(signed, fixture.public).setFavorite('track-1', false);
  });
}
