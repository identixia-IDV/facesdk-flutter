import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

const MethodChannel _channel = MethodChannel('IdentixiaFaceSdk');

/// Flutter API for Identixia Face SDK 1.3.0 (`com.identixia.facesdk.engine`).
class IdentixiaFaceSdk {
  IdentixiaFaceSdk._();

  static Future<Map<String, dynamic>> initialize({
    String licenseKey = '',
    int threadCount = 0,
  }) async {
    final raw = await _channel.invokeMethod<Object?>('initialize', {
      'licenseKey': licenseKey,
      'threadCount': threadCount,
    });
    return _map(raw);
  }

  static Future<void> close() async {
    await _channel.invokeMethod<void>('close');
  }

  static Future<SdkStatus> getStatus() async {
    final m = _map(await _channel.invokeMethod<Object?>('getStatus'));
    return SdkStatus.fromJson(m);
  }

  static Future<LicenseInfo> getLicense() async {
    return LicenseInfo.fromJson(_map(await _channel.invokeMethod<Object?>('getLicense')));
  }

  static Future<SdkCapabilities> getCapabilities() async {
    return SdkCapabilities.fromJson(
      _map(await _channel.invokeMethod<Object?>('getCapabilities')),
    );
  }

  static Future<SdkVersionInfo> getVersionInfo() async {
    return SdkVersionInfo.fromJson(
      _map(await _channel.invokeMethod<Object?>('getVersionInfo')),
    );
  }

  static Future<String> getMachineCode() async {
    final v = await _channel.invokeMethod<Object?>('getMachineCode');
    return v is String ? v : '';
  }

  static Future<List<FaceObservation>> detect(
    String imageBase64, {
    DetectOptions? options,
  }) async {
    final raw = await _channel.invokeMethod<Object?>('detect', {
      'imageBase64': imageBase64,
      if (options != null) 'options': jsonEncode(options.toJson()),
    });
    return _faceList(raw);
  }

  static Future<FaceObservation?> detectLargest(
    String imageBase64, {
    DetectOptions? options,
  }) async {
    final raw = await _channel.invokeMethod<Object?>('detectLargest', {
      'imageBase64': imageBase64,
      if (options != null) 'options': jsonEncode(options.toJson()),
    });
    if (raw == null) return null;
    final m = _map(raw);
    return m.isEmpty ? null : FaceObservation.fromJson(m);
  }

  static Future<String> extractTemplate(
    String imageBase64, {
    int faceIndex = 0,
    DetectOptions? options,
  }) async {
    final v = await _channel.invokeMethod<Object?>('extractTemplate', {
      'imageBase64': imageBase64,
      'faceIndex': faceIndex,
      if (options != null) 'options': jsonEncode(options.toJson()),
    });
    return v is String ? v : '';
  }

  static Future<double> compare(String probeTemplateB64, String referenceTemplateB64) async {
    final v = await _channel.invokeMethod<Object?>('compare', {
      'probeTemplate': probeTemplateB64,
      'referenceTemplate': referenceTemplateB64,
    });
    if (v is num) return v.toDouble();
    return -1;
  }

  static Future<Map<String, dynamic>> verify({
    required String probeImageBase64,
    required String referenceTemplateB64,
    double matchThreshold = 0.80,
  }) async {
    return _map(await _channel.invokeMethod<Object?>('verify', {
      'probeImageBase64': probeImageBase64,
      'referenceTemplate': referenceTemplateB64,
      'matchThreshold': matchThreshold,
    }));
  }

  static Future<Map<String, dynamic>> checkLiveness(String imageBase64) async {
    return _map(await _channel.invokeMethod<Object?>('checkLiveness', {
      'imageBase64': imageBase64,
    }));
  }

  static Future<Map<String, dynamic>> idvCheck({
    required String probeImageBase64,
    required String referenceTemplateB64,
    bool requireLiveness = true,
    double matchThreshold = 0.80,
  }) async {
    return _map(await _channel.invokeMethod<Object?>('idvCheck', {
      'probeImageBase64': probeImageBase64,
      'referenceTemplate': referenceTemplateB64,
      'requireLiveness': requireLiveness,
      'matchThreshold': matchThreshold,
    }));
  }

  static Future<Map<String, dynamic>> identify({
    required String probeImageBase64,
    required List<Map<String, dynamic>> gallery,
    double matchThreshold = 0.80,
    int maxCandidates = 5,
  }) async {
    return _map(await _channel.invokeMethod<Object?>('identify', {
      'probeImageBase64': probeImageBase64,
      'gallery': jsonEncode(gallery),
      'matchThreshold': matchThreshold,
      'maxCandidates': maxCandidates,
    }));
  }

  // Ready-made native UI flows ---------------------------------------------
  //
  // These present the SDK's own Compose / SwiftUI screens, so a Flutter app shows
  // exactly the UI the native samples show. The engine calls above stay available
  // for apps that draw their own camera UI.

  /// Capture one face with the SDK's capture screen (shutter gated on a single face).
  static Future<FaceFlowResult> startCaptureFlow({
    String lens = 'front',
    String? guidance,
  }) async {
    return _flow('startCaptureFlow', {
      'lens': lens,
      if (guidance != null) 'guidance': guidance,
    });
  }

  /// Capture a face and score passive liveness with the SDK's liveness screen.
  static Future<FaceFlowResult> startLivenessFlow({
    String lens = 'front',
    double? livenessThreshold,
  }) async {
    return _flow('startLivenessFlow', {
      'lens': lens,
      if (livenessThreshold != null) 'livenessThreshold': livenessThreshold,
    });
  }

  /// Run a challenge-response session with the SDK's active liveness screen.
  static Future<FaceFlowResult> startActiveLivenessFlow({
    String lens = 'front',
    double? livenessThreshold,
    int? challengeCount,
    bool? randomize,
    bool autoRestart = false,
  }) async {
    return _flow('startActiveLivenessFlow', {
      'lens': lens,
      'autoRestart': autoRestart,
      if (livenessThreshold != null) 'livenessThreshold': livenessThreshold,
      if (challengeCount != null) 'challengeCount': challengeCount,
      if (randomize != null) 'randomize': randomize,
    });
  }

  /// Capture a face and verify it against [referenceTemplateB64].
  ///
  /// With [requireLiveness] on, a probe that fails liveness never reaches the
  /// comparison — a presentation attack that matches is still an attack.
  static Future<FaceFlowResult> startVerificationFlow({
    required String referenceTemplateB64,
    String lens = 'front',
    bool requireLiveness = true,
    double? matchThreshold,
    double? livenessThreshold,
  }) async {
    return _flow('startVerificationFlow', {
      'referenceTemplate': referenceTemplateB64,
      'lens': lens,
      'requireLiveness': requireLiveness,
      if (matchThreshold != null) 'matchThreshold': matchThreshold,
      if (livenessThreshold != null) 'livenessThreshold': livenessThreshold,
    });
  }

  static Future<FaceFlowResult> _flow(String method, Map<String, dynamic> args) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return FaceFlowResult.fromJson(_map(raw));
  }

  // Active liveness --------------------------------------------------------

  static Future<String> activeLivenessStart({Map<String, dynamic>? policy}) async {
    final v = await _channel.invokeMethod<Object?>('activeLivenessStart', {
      if (policy != null) 'policy': jsonEncode(policy),
    });
    return v is String ? v : '';
  }

  static Future<Map<String, dynamic>> activeLivenessSubmitFrame({
    required String sessionId,
    required String imageBase64,
  }) async {
    return _map(await _channel.invokeMethod<Object?>('activeLivenessSubmitFrame', {
      'sessionId': sessionId,
      'imageBase64': imageBase64,
    }));
  }

  static Future<void> activeLivenessCancel(String sessionId) async {
    await _channel.invokeMethod<void>('activeLivenessCancel', {'sessionId': sessionId});
  }

  static Future<Map<String, dynamic>> activeLivenessGetState(String sessionId) async {
    return _map(await _channel.invokeMethod<Object?>('activeLivenessGetState', {
      'sessionId': sessionId,
    }));
  }

  static Future<Map<String, dynamic>> activeLivenessGetResult(String sessionId) async {
    return _map(await _channel.invokeMethod<Object?>('activeLivenessGetResult', {
      'sessionId': sessionId,
    }));
  }

  // Tracker ----------------------------------------------------------------

  static Future<String> trackerCreate() async {
    final v = await _channel.invokeMethod<Object?>('trackerCreate');
    return v is String ? v : '';
  }

  static Future<List<Map<String, dynamic>>> trackerFeed({
    required String trackerId,
    required String imageBase64,
  }) async {
    final raw = await _channel.invokeMethod<Object?>('trackerFeed', {
      'trackerId': trackerId,
      'imageBase64': imageBase64,
    });
    if (raw is! List) return const [];
    return raw.map((e) => _map(e)).toList(growable: false);
  }

  static Future<void> trackerSetName({
    required String trackerId,
    required int trackId,
    required String name,
  }) async {
    await _channel.invokeMethod<void>('trackerSetName', {
      'trackerId': trackerId,
      'trackId': trackId,
      'name': name,
    });
  }

  static Future<String> trackerName({
    required String trackerId,
    required int trackId,
  }) async {
    final v = await _channel.invokeMethod<Object?>('trackerName', {
      'trackerId': trackerId,
      'trackId': trackId,
    });
    return v is String ? v : '';
  }

  static Future<void> trackerLock({
    required String trackerId,
    required int trackId,
  }) async {
    await _channel.invokeMethod<void>('trackerLock', {
      'trackerId': trackerId,
      'trackId': trackId,
    });
  }

  static Future<void> trackerUnlock({
    required String trackerId,
    required int trackId,
  }) async {
    await _channel.invokeMethod<void>('trackerUnlock', {
      'trackerId': trackerId,
      'trackId': trackId,
    });
  }

  static Future<void> trackerPurge({
    required String trackerId,
    required int trackId,
  }) async {
    await _channel.invokeMethod<void>('trackerPurge', {
      'trackerId': trackerId,
      'trackId': trackId,
    });
  }

  static Future<String> trackerTemplateFor({
    required String trackerId,
    required int trackId,
  }) async {
    final v = await _channel.invokeMethod<Object?>('trackerTemplateFor', {
      'trackerId': trackerId,
      'trackId': trackId,
    });
    return v is String ? v : '';
  }

  static Future<List<Map<String, dynamic>>> trackerMatch({
    required String trackerId,
    required String templateB64,
    double threshold = 0.8,
    int maxCount = 5,
  }) async {
    final raw = await _channel.invokeMethod<Object?>('trackerMatch', {
      'trackerId': trackerId,
      'template': templateB64,
      'threshold': threshold,
      'maxCount': maxCount,
    });
    if (raw is! List) return const [];
    return raw.map((e) => _map(e)).toList(growable: false);
  }

  static Future<bool> trackerSave({
    required String trackerId,
    required String filePath,
  }) async {
    final v = await _channel.invokeMethod<Object?>('trackerSave', {
      'trackerId': trackerId,
      'filePath': filePath,
    });
    return v == true;
  }

  static Future<int> trackerLoad({
    required String trackerId,
    required String filePath,
  }) async {
    final v = await _channel.invokeMethod<Object?>('trackerLoad', {
      'trackerId': trackerId,
      'filePath': filePath,
    });
    return v is num ? v.toInt() : -1;
  }

  static Future<void> trackerClose(String trackerId) async {
    await _channel.invokeMethod<void>('trackerClose', {'trackerId': trackerId});
  }

  static Map<String, dynamic> _map(Object? raw) {
    if (raw is Map) {
      return Map<String, dynamic>.from(
        raw.map((k, v) => MapEntry(k.toString(), v)),
      );
    }
    if (raw is String && raw.isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is Map) return Map<String, dynamic>.from(d);
      } catch (_) {}
    }
    return {};
  }

  static List<FaceObservation> _faceList(Object? raw) {
    if (raw is List) {
      return raw.map((e) => FaceObservation.fromJson(_map(e))).toList(growable: false);
    }
    final decoded = _map(raw);
    if (decoded['faces'] is List) {
      return (decoded['faces'] as List)
          .map((e) => FaceObservation.fromJson(_map(e)))
          .toList(growable: false);
    }
    return const [];
  }
}
