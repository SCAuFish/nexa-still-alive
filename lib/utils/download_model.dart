import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// Model configuration class
class ModelConfig {
  final String folder;
  final ModelName name;
  final Map<String, String> download;
  final String type;
  final String modelName;

  const ModelConfig({
    required this.folder,
    required this.name,
    required this.download,
    required this.type,
    required this.modelName,
  });
}

/// Model name enum for identifying different models
enum ModelName {
  // omniNeural,
  // Add more model names here as needed
  LFM,
}

// Base URL for OmniNeural-4B-mobile on ModelScope
// const String _omniNeuralBaseUrl =
//     "https://modelscope.cn/models/NexaAIDev/OmniNeural-4B-mobile/resolve/master";

// Base URL for LFM2.5-1.2B-mobile on ModelScope
const String _lfmBaseUrl =
    "https://modelscope.cn/models/NexaAIDev/LFM2.5-1.2B-mobile/resolve/master";

/// Model list configuration/.gitattributes
final List<ModelConfig> modelList = [
  ModelConfig(
    folder: "LFM2.5-1.2B-mobile",
    name: ModelName.LFM,
    modelName: "files-2-2.nexa",
    type: "NPU",
    download: {
      ".gitattributes": "$_lfmBaseUrl/.gitattributes",
      "config.json": "$_lfmBaseUrl/config.json",
      "configuration.json": "$_lfmBaseUrl/configuration.json",
      "files-1-2.nexa": "$_lfmBaseUrl/files-1-2.nexa",
      "files-2-2.nexa": "$_lfmBaseUrl/files-2-2.nexa",
      "nexa.manifest": "$_lfmBaseUrl/nexa.manifest",
      "README.md": "$_lfmBaseUrl/README.md",
      "weights-1-2.nexa": "$_lfmBaseUrl/weights-1-2.nexa",
      "weights-2-2.nexa": "$_lfmBaseUrl/weights-2-2.nexa",
    },
  ),
  // ModelConfig(
  //   folder: "OmniNeural-4B",
  //   name: ModelName.omniNeural,
  //   download: {
  //     ".gitattributes": "$_omniNeuralBaseUrl/.gitattributes",
  //     "attachments-1-3.nexa": "$_omniNeuralBaseUrl/attachments-1-3.nexa",
  //     "attachments-2-3.nexa": "$_omniNeuralBaseUrl/attachments-2-3.nexa",
  //     "attachments-3-3.nexa": "$_omniNeuralBaseUrl/attachments-3-3.nexa",
  //     "config.json": "$_omniNeuralBaseUrl/config.json",
  //     "configuration.json": "$_omniNeuralBaseUrl/configuration.json",
  //     "files-1-1.nexa": "$_omniNeuralBaseUrl/files-1-1.nexa",
  //     "nexa.manifest": "$_omniNeuralBaseUrl/nexa.manifest",
  //     "README.md": "$_omniNeuralBaseUrl/README.md",
  //     "weights-1-8.nexa": "$_omniNeuralBaseUrl/weights-1-8.nexa",
  //     "weights-2-8.nexa": "$_omniNeuralBaseUrl/weights-2-8.nexa",
  //     "weights-3-8.nexa": "$_omniNeuralBaseUrl/weights-3-8.nexa",
  //     "weights-4-8.nexa": "$_omniNeuralBaseUrl/weights-4-8.nexa",
  //     "weights-5-8.nexa": "$_omniNeuralBaseUrl/weights-5-8.nexa",
  //     "weights-6-8.nexa": "$_omniNeuralBaseUrl/weights-6-8.nexa",
  //     "weights-7-8.nexa": "$_omniNeuralBaseUrl/weights-7-8.nexa",
  //     "weights-8-8.nexa": "$_omniNeuralBaseUrl/weights-8-8.nexa",
  //   },
  // ),
  // Add more model configurations here
];

final Dio _dio = Dio();

/// Get model config by name
ModelConfig? _getModelConfig(ModelName name) {
  try {
    return modelList.firstWhere((config) => config.name == name);
  } catch (e) {
    return null;
  }
}

/// Returns true only when all files in the model's download list exist under the model dir.
/// Use this to decide whether to skip download (e.g. after app was closed mid-download).
Future<bool> isModelDownloadComplete(ModelName name) async {
  final config = _getModelConfig(name);
  if (config == null) {
    return false;
  }

  final dir = await getModelDirectory(name);
  for (final filename in config.download.keys) {
    final file = File(p.join(dir, filename));
    if (!await file.exists()) {
      return false;
    }
  }
  return true;
}

/// Returns true only when all models in [modelList] are downloaded completely.
/// Use this to check if all configured models are ready.
Future<bool> areAllModelsDownloadComplete() async {
  for (final config in modelList) {
    if (!await isModelDownloadComplete(config.name)) {
      return false;
    }
  }
  return true;
}

String getModelName(ModelName name) {
  final config = _getModelConfig(name);
  if (config == null) {
    throw ArgumentError('Model config not found for name: $name');
  }
  return config.modelName;
}

/// Returns the app-accessible directory where model files are stored.
/// Path: $modelDir/{folder}/ (modelDir = application documents).
/// [name] is the model name enum to identify which model directory to get.
Future<String> getModelDirectory(ModelName name) async {
  final config = _getModelConfig(name);
  if (config == null) {
    throw ArgumentError('Model config not found for name: $name');
  }

  final modelDir = await getApplicationDocumentsDirectory();
  final modelPath = p.join(modelDir.path, config.folder);
  final dir = Directory(modelPath);
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return modelPath;
}

/// Downloads all model files to $modelDir/{folder}/...
/// Returns that directory path. [onProgress]: (current file, total files, received, total bytes).
/// [name] is the model name enum to identify which model to download.
Future<String> downloadModel(
  ModelName name, {
  void Function(int current, int total, int received, int totalBytes)?
  onProgress,
}) async {
  final config = _getModelConfig(name);
  if (config == null) {
    throw ArgumentError('Model config not found for name: $name');
  }

  final saveDir = await getModelDirectory(name);
  final total = config.download.length;
  int current = 0;

  for (final entry in config.download.entries) {
    current++;
    final filename = entry.key;
    final url = entry.value;
    final savePath = p.join(saveDir, filename);
    final cachePath = '$savePath.cache';

    await _dio.download(
      url,
      cachePath,
      onReceiveProgress: (received, totalBytes) {
        onProgress?.call(current, total, received, totalBytes);
      },
    );
    // Only rename to final name after full download, so partial .cache never counts as complete
    await File(cachePath).rename(savePath);
  }

  return saveDir;
}

/// Downloads all models in [modelList] sequentially.
/// [onProgress]: (current file, total files across all models, received, total bytes).
/// Returns a list of directory paths for all downloaded models.
Future<List<String>> downloadAllModels({
  void Function(int current, int total, int received, int totalBytes)?
  onProgress,
}) async {
  // Calculate total files across all models
  int totalFiles = 0;
  for (final config in modelList) {
    totalFiles += config.download.length;
  }

  int globalCurrent = 0;
  List<String> downloadedPaths = [];

  for (final config in modelList) {
    // Skip if already downloaded
    if (await isModelDownloadComplete(config.name)) {
      final dir = await getModelDirectory(config.name);
      downloadedPaths.add(dir);
      globalCurrent += config.download.length;
      continue;
    }

    final saveDir = await getModelDirectory(config.name);

    for (final entry in config.download.entries) {
      globalCurrent++;
      final filename = entry.key;
      final url = entry.value;
      final savePath = p.join(saveDir, filename);
      final cachePath = '$savePath.cache';

      await _dio.download(
        url,
        cachePath,
        onReceiveProgress: (received, totalBytes) {
          onProgress?.call(globalCurrent, totalFiles, received, totalBytes);
        },
      );
      // Only rename to final name after full download, so partial .cache never counts as complete
      await File(cachePath).rename(savePath);
    }

    downloadedPaths.add(saveDir);
  }

  return downloadedPaths;
}
