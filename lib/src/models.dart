class SdkStatus {
  const SdkStatus({required this.status, this.lastError = ''});

  final String status;
  final String lastError;

  factory SdkStatus.fromJson(Map<String, dynamic> j) => SdkStatus(
        status: (j['status'] ?? j['name'] ?? 'NOT_INITIALIZED').toString(),
        lastError: (j['lastError'] ?? '').toString(),
      );
}

class LicenseInfo {
  const LicenseInfo({
    required this.licensed,
    required this.level,
    required this.levelName,
    required this.recognition,
    required this.liveness,
    required this.label,
  });

  final bool licensed;
  final int level;
  final String levelName;
  final bool recognition;
  final bool liveness;
  final String label;

  factory LicenseInfo.fromJson(Map<String, dynamic> j) => LicenseInfo(
        licensed: j['licensed'] == true,
        level: j['level'] is num ? (j['level'] as num).toInt() : 0,
        levelName: (j['levelName'] ?? '').toString(),
        recognition: j['recognition'] == true,
        liveness: j['liveness'] == true,
        label: (j['label'] ?? '').toString(),
      );
}

class SdkCapabilities {
  const SdkCapabilities({
    required this.detection,
    required this.recognition,
    required this.passiveLiveness,
    required this.tracking,
    required this.activeLiveness,
  });

  final bool detection;
  final bool recognition;
  final bool passiveLiveness;
  final bool tracking;
  final bool activeLiveness;

  factory SdkCapabilities.fromJson(Map<String, dynamic> j) => SdkCapabilities(
        detection: j['detection'] != false,
        recognition: j['recognition'] == true,
        passiveLiveness: j['passiveLiveness'] == true,
        tracking: j['tracking'] == true,
        activeLiveness: j['activeLiveness'] == true,
      );
}

class SdkVersionInfo {
  const SdkVersionInfo({
    required this.sdkVersion,
    required this.modelId,
    required this.templateFormatVersion,
    required this.templateSizeBytes,
  });

  final String sdkVersion;
  final String modelId;
  final int templateFormatVersion;
  final int templateSizeBytes;

  factory SdkVersionInfo.fromJson(Map<String, dynamic> j) => SdkVersionInfo(
        sdkVersion: (j['sdkVersion'] ?? '').toString(),
        modelId: (j['modelId'] ?? '').toString(),
        templateFormatVersion:
            j['templateFormatVersion'] is num ? (j['templateFormatVersion'] as num).toInt() : 0,
        templateSizeBytes:
            j['templateSizeBytes'] is num ? (j['templateSizeBytes'] as num).toInt() : 0,
      );
}

class DetectOptions {
  const DetectOptions({
    this.wantPose = false,
    this.wantDemographics = false,
    this.wantExpression = false,
    this.wantQuality = false,
    this.wantLandmarks = false,
    this.wantLiveness = false,
  });

  final bool wantPose;
  final bool wantDemographics;
  final bool wantExpression;
  final bool wantQuality;
  final bool wantLandmarks;
  final bool wantLiveness;

  Map<String, dynamic> toJson() => {
        'wantPose': wantPose,
        'wantDemographics': wantDemographics,
        'wantExpression': wantExpression,
        'wantQuality': wantQuality,
        'wantLandmarks': wantLandmarks,
        'wantLiveness': wantLiveness,
      };
}

class FaceObservation {
  const FaceObservation({
    required this.bounds,
    required this.detectionConfidence,
    this.yaw,
    this.pitch,
    this.roll,
    this.age = -1,
    this.genderLabel = '',
    this.livenessScore,
    this.qualityScore,
    this.landmarks = const [],
  });

  final Map<String, num> bounds;
  final double detectionConfidence;
  final double? yaw;
  final double? pitch;
  final double? roll;
  final int age;
  final String genderLabel;
  final double? livenessScore;
  final double? qualityScore;
  final List<Map<String, double>> landmarks;

  factory FaceObservation.fromJson(Map<String, dynamic> j) {
    final b = j['bounds'];
    Map<String, num> bounds = const {'left': 0, 'top': 0, 'right': 0, 'bottom': 0};
    if (b is Map) {
      bounds = b.map((k, v) => MapEntry(k.toString(), v is num ? v : 0));
    }
    final lm = <Map<String, double>>[];
    if (j['landmarks'] is List) {
      for (final p in j['landmarks'] as List) {
        if (p is Map) {
          lm.add({
            'x': (p['x'] as num?)?.toDouble() ?? 0,
            'y': (p['y'] as num?)?.toDouble() ?? 0,
          });
        }
      }
    }
    return FaceObservation(
      bounds: bounds,
      detectionConfidence: (j['detectionConfidence'] as num?)?.toDouble() ?? 0,
      yaw: (j['yaw'] as num?)?.toDouble(),
      pitch: (j['pitch'] as num?)?.toDouble(),
      roll: (j['roll'] as num?)?.toDouble(),
      age: j['age'] is num ? (j['age'] as num).toInt() : -1,
      genderLabel: (j['genderLabel'] ?? '').toString(),
      livenessScore: (j['livenessScore'] as num?)?.toDouble(),
      qualityScore: (j['qualityScore'] as num?)?.toDouble(),
      landmarks: lm,
    );
  }
}

/// How a ready-made native UI flow ended.
///
/// Cancellation is an outcome, not a failure: a user who backs out has not hit an error.
enum FaceFlowStatus { success, cancelled, failure }

/// The result of a flow presented by the SDK's own native UI
/// (`startCaptureFlow`, `startLivenessFlow`, `startActiveLivenessFlow`,
/// `startVerificationFlow`).
///
/// [value] carries the same shapes the engine calls already return, so
/// `checkLiveness` and `startLivenessFlow` can share one parser.
class FaceFlowResult {
  const FaceFlowResult({
    required this.status,
    this.value = const {},
    this.error = '',
    this.message = '',
  });

  final FaceFlowStatus status;
  final Map<String, dynamic> value;
  final String error;
  final String message;

  bool get isSuccess => status == FaceFlowStatus.success;
  bool get isCancelled => status == FaceFlowStatus.cancelled;
  bool get isFailure => status == FaceFlowStatus.failure;

  /// Capture flow: JPEG bytes of the frame, base64 encoded.
  String? get imageBase64 => value['imageBase64'] as String?;

  /// Capture flow: the face found in the frame, when detection succeeded.
  FaceObservation? get face {
    final raw = value['face'];
    return raw is Map ? FaceObservation.fromJson(Map<String, dynamic>.from(raw)) : null;
  }

  /// Passive liveness flow.
  bool? get live => value['live'] as bool?;

  /// Passive liveness flow: 0..1, or null when the engine returned no score.
  double? get score => (value['score'] as num?)?.toDouble();

  /// Verification flow.
  bool? get matched => value['matched'] as bool?;

  /// Verification flow: 0..1 similarity.
  double? get similarity => (value['similarityScore'] as num?)?.toDouble();

  /// Active liveness flow.
  bool? get passed => value['passed'] as bool?;

  factory FaceFlowResult.fromJson(Map<String, dynamic> j) {
    final raw = (j['status'] ?? '').toString();
    final status = switch (raw) {
      'success' => FaceFlowStatus.success,
      'failure' => FaceFlowStatus.failure,
      _ => FaceFlowStatus.cancelled,
    };
    final value = j['value'];
    return FaceFlowResult(
      status: status,
      value: value is Map ? Map<String, dynamic>.from(value) : const {},
      error: (j['error'] ?? '').toString(),
      message: (j['message'] ?? '').toString(),
    );
  }
}
