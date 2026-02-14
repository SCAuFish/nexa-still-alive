import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:still_alive/hooks/use_redux.dart';
import 'package:still_alive/page.dart';
import 'package:still_alive/utils/download_model.dart';
import 'package:still_alive/utils/nexa_sdk_bridge.dart';
import 'package:still_alive/utils/redux_util.dart';

void main() async {
  // Ensure Flutter binding is initialized before using plugins
  WidgetsFlutterBinding.ensureInitialized();
  await initNexaSdk();
  // Initialize Redux store with SharedPreferences data
  await Reduxutil.init();

  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(statusBarColor: Colors.transparent),
  );
  runApp(StoreProvider(store: Reduxutil.store, child: const MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        appBarTheme: AppBarThemeData(backgroundColor: Colors.white),
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        scaffoldBackgroundColor: Colors.white,
      ),
      home: const ModelDownloadPage(),
    );
  }
}

/// Shows model download progress; navigates to [HomePage] only after download completes.
class ModelDownloadPage extends StatefulWidget {
  const ModelDownloadPage({super.key});

  @override
  State<ModelDownloadPage> createState() => _ModelDownloadPageState();
}

class _ModelDownloadPageState extends State<ModelDownloadPage> {
  int _currentFile = 0;
  int _totalFiles = 0;
  int _received = 0;
  int _totalBytes = 0;
  double _overallProgress = 0.0;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startDownload());
  }

  Future<void> _startDownload() async {
    // Skip download only when all model files exist (avoid incomplete state after mid-download exit)
    if (await areAllModelsDownloadComplete()) {
      if (!mounted) return;
      await _goToHome();
      return;
    }

    // Calculate total files across all models
    int totalFiles = 0;
    for (final config in modelList) {
      totalFiles += config.download.length;
    }

    setState(() {
      _totalFiles = totalFiles;
      _error = null;
    });

    try {
      await downloadAllModels(
        onProgress: (current, total, received, totalBytes) {
          if (!mounted) return;
          double overall = 0.0;
          if (total > 0) {
            if (totalBytes > 0) {
              overall = (current - 1) / total + (received / totalBytes) / total;
            } else {
              overall = current / total;
            }
          }
          setState(() {
            _currentFile = current;
            _totalFiles = total;
            _received = received;
            _totalBytes = totalBytes;
            _overallProgress = overall.clamp(0.0, 1.0);
          });
        },
      );
      if (!mounted) return;
      await _goToHome();
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _error = e.toString());
      debugPrintStack(stackTrace: st);
    }
  }

  Future<void> _goToHome() async {
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
  }

  String get _progressLabel {
    if (_totalFiles == 0) return 'Preparing...';
    if (_totalBytes > 0) {
      final rec = _received / (1024 * 1024);
      final tot = _totalBytes / (1024 * 1024);
      return 'File $_currentFile/$_totalFiles · ${rec.toStringAsFixed(1)} / ${tot.toStringAsFixed(1)} MB';
    }
    return 'File $_currentFile/$_totalFiles';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Downloading model',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                _error ?? _progressLabel,
                style: TextStyle(
                  fontSize: 14,
                  color: _error != null ? Colors.red : Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              LinearProgressIndicator(
                value: _error != null ? null : _overallProgress,
                backgroundColor: Colors.grey.shade200,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Colors.deepPurple,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () {
                    setState(() => _error = null);
                    _startDownload();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
