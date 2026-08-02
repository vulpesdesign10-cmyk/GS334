import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/print_job.dart';

class CloudApiException implements Exception {
  const CloudApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class CloudApi {
  CloudApi({required String baseUrl, required this.client})
      : baseUrl = _normalizeBaseUrl(baseUrl);

  final http.Client client;
  final String baseUrl;
  String token = '';

  static String _normalizeBaseUrl(String value) {
    var result = value.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    if (!result.startsWith('https://') && !result.startsWith('http://')) {
      result = 'https://$result';
    }
    return result;
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> get _headers => <String, String>{
        'content-type': 'application/json',
        if (token.isNotEmpty) 'authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> _decode(http.Response response) async {
    Map<String, dynamic> body = <String, dynamic>{};
    if (response.body.trim().isNotEmpty) {
      try {
        final value = jsonDecode(response.body);
        if (value is Map) body = Map<String, dynamic>.from(value);
      } catch (_) {
        // Keep empty body and report HTTP status below.
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CloudApiException(
        body['error']?.toString() ?? 'HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  Future<String> login({required String username, required String password}) async {
    final response = await client
        .post(
          _uri('/api/login'),
          headers: const <String, String>{'content-type': 'application/json'},
          body: jsonEncode(<String, dynamic>{'username': username, 'password': password}),
        )
        .timeout(const Duration(seconds: 15));
    final body = await _decode(response);
    final nextToken = body['token']?.toString() ?? '';
    if (nextToken.isEmpty) throw const CloudApiException('Máy chủ không trả về token đăng nhập.');
    token = nextToken;
    return nextToken;
  }

  Future<void> heartbeat({
    required String printerHost,
    required int printerPort,
    required String device,
  }) async {
    final response = await client
        .post(
          _uri('/api/print/gateway/heartbeat'),
          headers: _headers,
          body: jsonEncode(<String, dynamic>{
            'host': printerHost,
            'port': printerPort,
            'device': device,
            'app': 'GS334 Print Hub iPhone',
          }),
        )
        .timeout(const Duration(seconds: 12));
    await _decode(response);
  }

  Future<PrintJob?> nextJob() async {
    final response = await client
        .get(_uri('/api/print/jobs/next'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    final body = await _decode(response);
    final rawJob = body['job'];
    if (rawJob is Map) return PrintJob.fromJson(Map<String, dynamic>.from(rawJob));
    return null;
  }

  Future<void> completeJob({required String id, required bool ok, String? error}) async {
    final response = await client
        .post(
          _uri('/api/print/jobs/$id/complete'),
          headers: _headers,
          body: jsonEncode(<String, dynamic>{'ok': ok, 'error': error}),
        )
        .timeout(const Duration(seconds: 12));
    await _decode(response);
  }
}
