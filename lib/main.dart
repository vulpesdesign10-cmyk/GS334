import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'models/print_job.dart';
import 'services/cloud_api.dart';
import 'services/printer_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GS334PrintHubApp());
}

class GS334PrintHubApp extends StatelessWidget {
  const GS334PrintHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF087A43);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GS334 Print Hub',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: green),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
      ),
      home: const HubPage(),
    );
  }
}

class HubPage extends StatefulWidget {
  const HubPage({super.key});
  @override
  State<HubPage> createState() => _HubPageState();
}

class _HubPageState extends State<HubPage> with WidgetsBindingObserver {
  static const _secureStorage = FlutterSecureStorage();
  static const _defaultCloud = 'https://appgs334.giatsay334-7d8.workers.dev';

  final cloudController = TextEditingController(text: _defaultCloud);
  final usernameController = TextEditingController(text: 'admin');
  final passwordController = TextEditingController();
  final hostController = TextEditingController(text: '192.168.1.150');
  final portController = TextEditingController(text: '9100');

  final http.Client _httpClient = http.Client();
  final PrinterService _printer = const PrinterService();
  CloudApi? _api;
  Timer? _pollTimer;
  String _token = '';
  String _status = 'Chưa bật Print Hub';
  String _lastPrint = 'Chưa có';
  bool _running = false;
  bool _working = false;
  int _successCount = 0;
  int _failureCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _httpClient.close();
    cloudController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    hostController.dispose();
    portController.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _running) {
      _setStatus('Đã quay lại ứng dụng · tiếp tục nhận lệnh');
      _schedulePoll(immediate: true);
    }
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    cloudController.text = prefs.getString('cloudUrl') ?? _defaultCloud;
    usernameController.text = prefs.getString('username') ?? 'admin';
    hostController.text = prefs.getString('printerHost') ?? '192.168.1.150';
    portController.text = prefs.getString('printerPort') ?? '9100';
    _token = await _secureStorage.read(key: 'authToken') ?? '';
    _api = CloudApi(baseUrl: cloudController.text, client: _httpClient)..token = _token;
    if (mounted) setState(() {});
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cloudUrl', cloudController.text.trim());
    await prefs.setString('username', usernameController.text.trim());
    await prefs.setString('printerHost', hostController.text.trim());
    await prefs.setString('printerPort', portController.text.trim());
    if (_token.isEmpty) {
      await _secureStorage.delete(key: 'authToken');
    } else {
      await _secureStorage.write(key: 'authToken', value: _token);
    }
  }

  int get _printerPort => int.tryParse(portController.text.trim()) ?? 9100;

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  Future<void> _login() async {
    if (_working) return;
    setState(() {
      _working = true;
      _status = 'Đang đăng nhập...';
    });
    try {
      final api = CloudApi(baseUrl: cloudController.text, client: _httpClient);
      _token = await api.login(
        username: usernameController.text.trim(),
        password: passwordController.text,
      );
      _api = api;
      await _persist();
      passwordController.clear();
      _setStatus('Đăng nhập thành công');
    } catch (error) {
      _setStatus('Đăng nhập thất bại: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _testPrinter() async {
    if (_working) return;
    setState(() {
      _working = true;
      _status = 'Đang kết nối máy in...';
    });
    try {
      await _printer.testPrint(host: hostController.text.trim(), port: _printerPort);
      await _persist();
      _setStatus('Máy in đã nhận phiếu thử');
    } catch (error) {
      _setStatus('Kiểm tra máy in thất bại: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _toggleHub() async {
    if (_running) {
      _pollTimer?.cancel();
      await WakelockPlus.disable();
      setState(() {
        _running = false;
        _status = 'Print Hub đã dừng';
      });
      return;
    }
    if (_token.isEmpty || _api == null) {
      _setStatus('Hãy đăng nhập trước khi bật Print Hub');
      return;
    }
    await _persist();
    await WakelockPlus.enable();
    setState(() {
      _running = true;
      _status = 'Print Hub đang chạy';
    });
    _schedulePoll(immediate: true);
  }

  void _schedulePoll({bool immediate = false}) {
    _pollTimer?.cancel();
    if (!_running) return;
    _pollTimer = Timer(immediate ? Duration.zero : const Duration(seconds: 2), () async {
      await _pollOnce();
      _schedulePoll();
    });
  }

  Future<void> _pollOnce() async {
    if (!_running || _working || _api == null) return;
    try {
      await _api!.heartbeat(
        printerHost: hostController.text.trim(),
        printerPort: _printerPort,
        device: '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      );
      final job = await _api!.nextJob();
      if (job != null) await _handleJob(job);
    } on CloudApiException catch (error) {
      if (error.statusCode == 401) {
        _token = '';
        _api?.token = '';
        await _persist();
        await WakelockPlus.disable();
        setState(() {
          _running = false;
          _status = 'Phiên đăng nhập hết hạn · đăng nhập lại';
        });
      } else {
        _setStatus('Cloud tạm lỗi: ${error.message}');
      }
    } catch (error) {
      _setStatus('Hub đang chờ kết nối lại: $error');
    }
  }

  Future<void> _handleJob(PrintJob job) async {
    if (job.id.isEmpty) return;
    setState(() {
      _working = true;
      _status = 'Đang in ${job.kind}...';
    });
    bool ok = false;
    String? errorText;
    try {
      await _printer.printJob(
        job: job,
        defaultHost: hostController.text.trim(),
        defaultPort: _printerPort,
      );
      ok = true;
      _successCount += 1;
      _lastPrint = '${job.kind} · ${DateTime.now().toLocal().toString().substring(0, 19)}';
      _setStatus('In thành công');
    } catch (error) {
      errorText = error.toString();
      _failureCount += 1;
      _setStatus('In thất bại: $errorText');
    } finally {
      try {
        await _api!.completeJob(id: job.id, ok: ok, error: errorText);
      } catch (completeError) {
        _setStatus('$_status · chưa xác nhận được Cloud: $completeError');
      }
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF087A43);
    final statusColor = _running ? green : Colors.grey;
    return Scaffold(
      appBar: AppBar(
        title: const Text('GS334 Print Hub'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(Icons.circle, size: 12, color: statusColor),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_status, style: const TextStyle(fontWeight: FontWeight.w700))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('Lần in cuối: $_lastPrint'),
                    const SizedBox(height: 4),
                    Text('Thành công: $_successCount  ·  Lỗi: $_failureCount'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text('Tài khoản GS334', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(controller: cloudController, keyboardType: TextInputType.url, autocorrect: false, decoration: const InputDecoration(labelText: 'Link GS334 Cloud')),
            const SizedBox(height: 10),
            TextField(controller: usernameController, autocorrect: false, decoration: const InputDecoration(labelText: 'Tài khoản')),
            const SizedBox(height: 10),
            TextField(controller: passwordController, obscureText: true, enableSuggestions: false, autocorrect: false, decoration: const InputDecoration(labelText: 'Mật khẩu')),
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: _working ? null : _login, icon: const Icon(Icons.login), label: const Text('Đăng nhập & lưu')),
            const SizedBox(height: 20),
            const Text('Máy in tại tiệm', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(child: TextField(controller: hostController, keyboardType: TextInputType.number, autocorrect: false, decoration: const InputDecoration(labelText: 'IP máy in'))),
                const SizedBox(width: 10),
                SizedBox(width: 105, child: TextField(controller: portController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Port'))),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _working ? null : _testPrinter, icon: const Icon(Icons.print_outlined), label: const Text('In phiếu thử')),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _working ? null : _toggleHub,
              style: FilledButton.styleFrom(backgroundColor: _running ? Colors.red : green),
              icon: Icon(_running ? Icons.stop_circle_outlined : Icons.play_circle_outline),
              label: Text(_running ? 'Dừng Print Hub' : 'Bật Print Hub'),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFF1F6F3), borderRadius: BorderRadius.circular(14)),
              child: const Text(
                'iPhone phải cùng Wi-Fi với máy in và cho phép quyền Mạng cục bộ. Khi dùng, để GS334 Print Hub mở trên màn hình. iOS có thể tạm dừng app nếu chuyển xuống nền hoặc khóa máy lâu.',
                style: TextStyle(height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
