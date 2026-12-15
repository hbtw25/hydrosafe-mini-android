import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'domain.dart';

const endpoint =
    'https://hydrosafe-mini-iot.stephen-rubi-7906.chatgpt.site/api/tank';
typedef Batch = ({int now, List<Reading> items});

class UserError implements Exception {
  const UserError(this.message);
  final String message;
}

abstract interface class TankRepository {
  Future<Batch> fetch(String token, int since);
  Future<String> send(String token, String action);
}

class TankApi implements TankRepository {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  void close() => _client.close(force: true);

  Future<Object?> _request(
    String token, {
    int since = 0,
    String? action,
  }) async {
    final uri = Uri.parse(endpoint)
        .replace(queryParameters: {'since': since.toString()});
    final request = await _client.openUrl(action == null ? 'GET' : 'POST', uri);
    request.followRedirects = false;
    request.headers.set('OAI-Sites-Authorization', 'Bearer $token');
    request.headers.set('X-HydroSafe', 'mini');
    request.headers.set('X-HydroSafe-Client', 'android');
    request.headers.set('Accept', 'application/json');
    if (action != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({'action': action}));
    }
    final response = await request.close().timeout(const Duration(seconds: 7));
    final data = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 7));
    if (response.statusCode == 409) throw UserError(jsonDecode(data) as String);
    if (response.statusCode == 401 ||
        response.statusCode == 403 ||
        response.isRedirect ||
        response.headers.contentType?.mimeType == 'text/html') {
      throw const UserError(
        'Akses ditolak. Periksa token layanan di Pengaturan.',
      );
    }
    if (response.statusCode != 200) {
      throw UserError('Server tidak tersedia (HTTP ${response.statusCode}).');
    }
    return jsonDecode(data);
  }

  @override
  Future<Batch> fetch(String token, int since) async {
    final result = await _request(token, since: since) as Map<String, dynamic>;
    return (
      now: result['now'] as int,
      items: (result['items'] as List<dynamic>)
          .map((e) => Reading.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  @override
  Future<String> send(String token, String action) async =>
      await _request(token, action: action) as String;
}
