import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

const apiBase = 'https://soundify.easyfound.ir/api/v1/';

Dio createHttpClient() => Dio(
  BaseOptions(
    baseUrl: apiBase,
    connectTimeout: const Duration(seconds: 10),
    sendTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
    headers: {'Accept': 'application/json'},
  ),
);

abstract interface class TokenVault {
  Future<Tokens?> read();
  Future<void> write(Tokens? tokens);
}

class SecureTokenVault implements TokenVault {
  SecureTokenVault([this.storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage storage;
  static const _key = 'soundify.session.v1';

  @override
  Future<Tokens?> read() async {
    final value = await storage.read(key: _key);
    return value == null
        ? null
        : Tokens.fromJson(jsonDecode(value) as Map<String, dynamic>);
  }

  @override
  Future<void> write(Tokens? tokens) => tokens == null
      ? storage.delete(key: _key)
      : storage.write(key: _key, value: jsonEncode(tokens.toJson()));
}

class Session extends ChangeNotifier {
  Session(this._vault, this._authHttp);

  final TokenVault _vault;
  final Dio _authHttp;
  Tokens? _tokens;
  Tokens? get tokens => _tokens;
  int _epoch = 0;
  int get epoch => _epoch;
  Future<Tokens?>? _refreshing;
  Future<void> _lastWrite = Future.value();

  Future<void> restore() async {
    _tokens = await _vault.read();
  }

  Future<void> open(Tokens tokens) async {
    _epoch++;
    _refreshing = null;
    _tokens = tokens;
    await _persist(tokens);
  }

  Future<void> clear() async {
    _epoch++;
    _refreshing = null;
    _tokens = null;
    notifyListeners();
    await _persist(null);
  }

  Future<void> _persist(Tokens? tokens) {
    final write = _lastWrite.then((_) => _vault.write(tokens));
    _lastWrite = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  Future<Tokens?> refreshAfter(String rejected, int requestEpoch) async {
    final current = _tokens;
    if (current == null || requestEpoch != _epoch) return null;
    if (current.access != rejected) return current;

    final inFlight = _refreshing;
    if (inFlight != null) return inFlight;

    final refresh = _exchange(current.refresh, requestEpoch);
    _refreshing = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(_refreshing, refresh)) _refreshing = null;
    }
  }

  Future<Tokens?> _exchange(String refresh, int requestEpoch) async {
    try {
      final response = await _authHttp.post<Map<String, dynamic>>(
        'auth/token/refresh',
        data: {'refresh': refresh},
      );
      if (requestEpoch != _epoch) return null;

      final rotated = Tokens.fromJson(response.data!);
      await _persist(rotated);
      if (requestEpoch != _epoch) return null;
      _tokens = rotated;
      return rotated;
    } on DioException catch (error) {
      final failure = ApiFailure.fromDio(error);
      final status = failure.status;
      if (requestEpoch == _epoch &&
          (status == 400 || status == 401 || status == 403)) {
        await clear();
        return null;
      }
      rethrow;
    }
  }
}

class SessionInterceptor extends Interceptor {
  SessionInterceptor(this._client, this._session);

  final Dio _client;
  final Session _session;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.extra['authenticated'] == true) {
      final token = _session.tokens?.access;
      if (options.extra['retried'] != true) {
        options.extra['epoch'] = _session.epoch;
      }
      if (token != null && options.extra['epoch'] == _session.epoch) {
        options.extra['access'] = token;
        options.headers['Authorization'] = 'Bearer $token';
      } else {
        handler.reject(
          DioException(
            requestOptions: options,
            error: const ApiFailure('برای ادامه دوباره وارد حساب شوید.'),
          ),
        );
        return;
      }
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final error = err;
    final options = error.requestOptions;
    final access = options.extra['access'];
    final epoch = options.extra['epoch'];
    if (error.response?.statusCode != 401 ||
        access is! String ||
        epoch is! int) {
      handler.next(error);
      return;
    }
    if (options.extra['retried'] == true) {
      try {
        if (_session.epoch == epoch && _session.tokens?.access == access) {
          await _session.clear();
        }
        handler.next(error);
      } catch (failure) {
        handler.next(DioException(requestOptions: options, error: failure));
      }
      return;
    }

    try {
      final refreshed = await _session.refreshAfter(access, epoch);
      if (refreshed == null || options.cancelToken?.isCancelled == true) {
        handler.next(error);
        return;
      }
      final retried = await _client.fetch<dynamic>(
        options.copyWith(extra: {...options.extra, 'retried': true}),
      );
      handler.resolve(retried);
    } on DioException catch (failure) {
      handler.next(failure);
    } catch (failure) {
      handler.next(DioException(requestOptions: options, error: failure));
    }
  }
}

class ApiFailure implements Exception {
  const ApiFailure(this.message, {this.status, this.code, this.retryAfter});

  factory ApiFailure.fromDio(DioException error) {
    if (error.error case final ApiFailure failure) return failure;
    final response = error.response;
    final body = response?.data;
    final envelope = body is Map ? body['error'] : null;
    final code = envelope is Map ? envelope['code'] as String? : null;
    final details = envelope is Map ? envelope['details'] : null;
    final retryAfter =
        int.tryParse(response?.headers.value('retry-after') ?? '') ??
        (details is Map
            ? int.tryParse(
                '${details['retry_after'] ?? details['resend_after']}',
              )
            : null);
    final status = response?.statusCode;
    final message = switch (code) {
      'invalid_credentials' => 'ایمیل یا رمز عبور درست نیست.',
      'account_not_verified' => 'ابتدا ایمیل خود را تأیید کنید.',
      'account_disabled' => 'این حساب غیرفعال است.',
      'email_already_exists' => 'این ایمیل قبلاً ثبت شده است.',
      'username_already_exists' => 'این نام کاربری قبلاً ثبت شده است.',
      'invalid_email' => 'ایمیل معتبر وارد کنید.',
      'weak_password' => 'رمز عبور شرایط لازم را ندارد.',
      'invalid_otp' => 'کد واردشده درست نیست.',
      'expired_otp' || 'otp_expired' => 'کد منقضی شده است. کد جدید بگیرید.',
      'user_not_found' => 'حساب فعالی با این ایمیل پیدا نشد.',
      _ => switch (status ?? 0) {
        400 || 422 => 'اطلاعات واردشده را بررسی کنید و دوباره تلاش کنید.',
        401 => 'برای ادامه دوباره وارد حساب شوید.',
        403 => 'دسترسی به این بخش ممکن نیست.',
        404 => 'مورد درخواستی پیدا نشد.',
        409 => 'این مورد قبلاً ثبت شده است.',
        429 => 'برای درخواست دوباره کمی صبر کنید.',
        >= 500 => 'سرور پاسخ نداد. دوباره تلاش کنید.',
        _ => 'ارتباط برقرار نشد. اتصال اینترنت را بررسی کنید.',
      },
    };
    return ApiFailure(
      message,
      status: status,
      code: code,
      retryAfter: retryAfter,
    );
  }

  final String message;
  final int? status;
  final String? code;
  final int? retryAfter;

  @override
  String toString() => message;
}

String errorMessage(Object error) =>
    error is ApiFailure ? error.message : 'عملیات کامل نشد. دوباره تلاش کنید.';
