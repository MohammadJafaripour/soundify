import 'package:dio/dio.dart';

import 'models.dart';
import 'network.dart';

class Backend {
  Backend(this._http, this._publicHttp);

  final Dio _http;
  final Dio _publicHttp;
  static const _signed = {'authenticated': true};

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, Object>? data,
    Map<String, Object>? query,
    bool signed = false,
    Dio? client,
  }) async {
    try {
      final response = await (client ?? _http).request<dynamic>(
        path,
        data: data,
        queryParameters: query,
        options: Options(method: method, extra: signed ? {..._signed} : null),
      );
      if (response.statusCode == 204 || response.data == null) return const {};
      return response.data as Map<String, dynamic>;
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  Future<Tokens> login(String email, String password) async => Tokens.fromJson(
    await _request(
      'POST',
      'auth/login',
      data: {'email': email, 'password': password},
    ),
  );

  Future<void> register(String email, String username, String password) =>
      _request(
        'POST',
        'auth/register',
        data: {'email': email, 'username': username, 'password': password},
      );

  Future<int> requestCode(String email, {required bool reset}) async {
    final response = await _request(
      'POST',
      reset ? 'auth/password/reset/request' : 'auth/otp/request',
      data: {'email': email},
    );
    return response['resend_after'] as int? ?? 60;
  }

  Future<void> verify(String email, String code) =>
      _request('POST', 'auth/otp/verify', data: {'email': email, 'code': code});

  Future<void> resetPassword(String email, String code, String password) =>
      _request(
        'POST',
        'auth/password/reset/confirm',
        data: {'email': email, 'code': code, 'new_password': password},
      );

  Future<void> logout(Tokens tokens) async {
    try {
      await _publicHttp.post<void>(
        'auth/logout',
        data: {'refresh': tokens.refresh},
        options: Options(headers: {'Authorization': 'Bearer ${tokens.access}'}),
      );
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  Future<Profile> profile() async =>
      Profile.fromJson(await _request('GET', 'users/me', signed: true));

  Future<Page<Track>> tracks(
    int page, {
    String? query,
    String? artist,
    bool featured = false,
  }) async => Page.fromJson(
    await _request(
      'GET',
      featured ? 'tracks/featured' : 'tracks',
      signed: true,
      query: {'page': page, 'page_size': 20, 'q': ?query, 'artist': ?artist},
    ),
    Track.fromJson,
  );

  Future<Page<Track>> favorites(int page) async => Page.fromJson(
    await _request(
      'GET',
      'favorites',
      signed: true,
      query: {'page': page, 'page_size': 50},
    ),
    Track.fromJson,
  );

  Future<void> setFavorite(String id, bool favorite) => favorite
      ? _request('POST', 'favorites', signed: true, data: {'track_id': id})
      : _request(
          'DELETE',
          'favorites/${Uri.encodeComponent(id)}',
          signed: true,
        );

  Future<Page<Playlist>> playlists(int page) async => Page.fromJson(
    await _request('GET', 'playlists', signed: true, query: {'page': page}),
    Playlist.fromJson,
  );

  Future<Playlist> playlist(int id) async =>
      Playlist.fromJson(await _request('GET', 'playlists/$id', signed: true));

  Future<Playlist> savePlaylist({
    int? id,
    required String name,
    required String description,
  }) async => Playlist.fromJson(
    await _request(
      id == null ? 'POST' : 'PATCH',
      id == null ? 'playlists' : 'playlists/$id',
      signed: true,
      data: {'name': name, 'description': description},
    ),
  );

  Future<void> deletePlaylist(int id) =>
      _request('DELETE', 'playlists/$id', signed: true);

  Future<void> addTrack(int playlistId, String trackId) => _request(
    'POST',
    'playlists/$playlistId/tracks',
    signed: true,
    data: {'track_id': trackId},
  );

  Future<void> removeTrack(int playlistId, String trackId) => _request(
    'DELETE',
    'playlists/$playlistId/tracks/${Uri.encodeComponent(trackId)}',
    signed: true,
  );
}
