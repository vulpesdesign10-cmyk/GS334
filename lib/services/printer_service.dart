import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models/print_job.dart';

class PrinterException implements Exception {
  const PrinterException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PrinterService {
  const PrinterService();

  Future<void> sendRaw({
    required String host,
    required int port,
    required Uint8List data,
  }) async {
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: const Duration(seconds: 7));
      socket.add(data);
      await socket.flush().timeout(const Duration(seconds: 10));
      await socket.close();
    } on SocketException catch (error) {
      throw PrinterException('Không kết nối được $host:$port (${error.message}).');
    } on TimeoutException {
      socket?.destroy();
      throw const PrinterException('Máy in phản hồi quá chậm hoặc không phản hồi.');
    } finally {
      socket?.destroy();
    }
  }

  Future<void> testPrint({required String host, required int port}) async {
    final data = BytesBuilder(copy: false)
      ..add(<int>[0x1b, 0x40, 0x1b, 0x61, 0x01, 0x1b, 0x45, 0x01])
      ..add(ascii.encode('GS334 PRINT HUB\n'))
      ..add(<int>[0x1b, 0x45, 0x00])
      ..add(ascii.encode('KET NOI THANH CONG\n'))
      ..add(ascii.encode('$host:$port\n\n\n'))
      ..add(<int>[0x1d, 0x56, 0x00]);
    await sendRaw(host: host, port: port, data: data.takeBytes());
  }

  Future<void> printJob({
    required PrintJob job,
    required String defaultHost,
    required int defaultPort,
  }) async {
    final payload = job.payload;
    final host = payload['host']?.toString().trim().isNotEmpty == true
        ? payload['host'].toString().trim()
        : defaultHost;
    final port = (payload['port'] as num?)?.toInt() ?? defaultPort;

    if (job.kind == 'receipt' && payload['rasterCopies'] is List) {
      final copies = (payload['rasterCopies'] as List)
          .map((value) => value.toString())
          .where((value) => value.isNotEmpty)
          .toList(growable: false);
      if (copies.isEmpty) throw const PrinterException('Phiếu không có dữ liệu Raster.');

      final settings = payload['settings'] is Map
          ? Map<String, dynamic>.from(payload['settings'] as Map)
          : <String, dynamic>{};
      for (var index = 0; index < copies.length; index++) {
        final data = BytesBuilder(copy: false)
          ..add(<int>[0x1b, 0x40])
          ..add(base64Decode(copies[index]));

        final cutBetween = settings['receiptCutBetweenCopies'] != false;
        final finalCut = settings['receiptFinalCut'] != false;
        final shouldCut = (index < copies.length - 1 && cutBetween) ||
            (index == copies.length - 1 && finalCut);
        if (shouldCut) {
          final feed = ((settings['receiptFeedBeforeCut'] as num?)?.toInt() ?? 3).clamp(0, 10);
          data.add(<int>[0x1b, 0x64, feed]);
          data.add(settings['receiptCutMode'] == 'partial'
              ? <int>[0x1d, 0x56, 0x01]
              : <int>[0x1d, 0x56, 0x00]);
        }
        await sendRaw(host: host, port: port, data: data.takeBytes());
        if (index < copies.length - 1) {
          await Future<void>.delayed(const Duration(milliseconds: 450));
        }
      }
      return;
    }

    final rawBase64 = payload['rawBase64']?.toString() ?? '';
    if (rawBase64.isEmpty) {
      throw PrinterException('Lệnh ${job.kind} không có rawBase64 hoặc rasterCopies.');
    }
    await sendRaw(host: host, port: port, data: base64Decode(rawBase64));
  }
}
