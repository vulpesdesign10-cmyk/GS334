import 'dart:convert';

class PrintJob {
  const PrintJob({
    required this.id,
    required this.kind,
    required this.payload,
  });

  final String id;
  final String kind;
  final Map<String, dynamic> payload;

  factory PrintJob.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    Map<String, dynamic> payload;
    if (rawPayload is Map<String, dynamic>) {
      payload = rawPayload;
    } else if (rawPayload is Map) {
      payload = Map<String, dynamic>.from(rawPayload);
    } else if (rawPayload is String && rawPayload.trim().isNotEmpty) {
      final decoded = jsonDecode(rawPayload);
      payload = decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
    } else {
      payload = <String, dynamic>{};
    }

    return PrintJob(
      id: json['id']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      payload: payload,
    );
  }
}
