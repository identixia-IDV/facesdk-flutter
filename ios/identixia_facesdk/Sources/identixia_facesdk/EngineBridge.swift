import Foundation
import IdentixiaFaceEngine

enum EngineBridge {
  static func status() -> [String: Any] {
    [
      "status": String(describing: IdentixiaFaceSdk.status),
      "lastError": IdentixiaFaceSdk.lastError,
    ]
  }

  static func license() -> [String: Any] {
    let l = IdentixiaFaceSdk.license
    return [
      "licensed": l.licensed,
      "level": l.level,
      "levelName": l.levelName,
      "recognition": l.recognition,
      "liveness": l.liveness,
      "label": l.label,
    ]
  }

  static func capabilities() -> [String: Any] {
    let c = IdentixiaFaceSdk.capabilities()
    return [
      "detection": c.detection,
      "recognition": c.recognition,
      "passiveLiveness": c.passiveLiveness,
      "tracking": c.tracking,
      "activeLiveness": c.activeLiveness,
    ]
  }

  static func versionInfo() -> [String: Any] {
    let v = IdentixiaFaceSdk.versionInfo()
    return [
      "sdkVersion": v.sdkVersion,
      "modelId": v.modelId,
      "templateFormatVersion": v.templateFormatVersion,
      "templateSizeBytes": v.templateSizeBytes,
    ]
  }

  static func openImage(_ args: [String: Any], key: String = "imageBase64") throws -> FaceImage {
    guard let b64 = args[key] as? String, let data = Data(base64Encoded: b64) else {
      throw FaceSdkError(.invalidImage, "imageBase64 required")
    }
    return try FaceImage(jpeg: data)
  }

  static func detectOptions(_ json: String?) -> DetectOptions {
    guard let json, let data = json.data(using: .utf8),
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return .boxesOnly }
    return DetectOptions(
      wantLiveness: obj["wantLiveness"] as? Bool ?? false,
      wantQuality: obj["wantQuality"] as? Bool ?? false,
      wantPose: obj["wantPose"] as? Bool ?? false,
      wantDemographics: obj["wantDemographics"] as? Bool ?? false,
      wantExpression: obj["wantExpression"] as? Bool ?? false,
      wantLandmarks: obj["wantLandmarks"] as? Bool ?? false
    )
  }

  static func observation(_ face: FaceObservation) -> [String: Any] {
    var lm: [[String: Double]] = []
    for p in face.landmarks {
      lm.append(["x": Double(p.x), "y": Double(p.y)])
    }
    return [
      "bounds": [
        "left": face.bounds.minX,
        "top": face.bounds.minY,
        "right": face.bounds.maxX,
        "bottom": face.bounds.maxY,
      ],
      "detectionConfidence": Double(face.detectionConfidence),
      "yaw": face.pose.yaw,
      "pitch": face.pose.pitch,
      "roll": face.pose.roll,
      "age": face.demographics.age,
      "genderLabel": face.demographics.genderLabel,
      "livenessScore": face.livenessScore,
      "qualityScore": face.qualityScore,
      "landmarks": lm,
    ]
  }

  static func templateB64(_ template: FaceTemplate) -> String {
    FaceTemplateCodec.encode(template).base64EncodedString()
  }

  static func template(from b64: String) throws -> FaceTemplate {
    guard let data = Data(base64Encoded: b64.trimmingCharacters(in: .whitespacesAndNewlines)) else {
      throw FaceSdkError(.incompatibleTemplate, "Invalid template base64")
    }
    return try FaceTemplateCodec.decode(data)
  }

  static func verification(_ r: VerificationResult) -> [String: Any] {
    [
      "decision": String(describing: r.decision),
      "matched": r.matched,
      "similarityScore": Double(r.similarityScore),
      "appliedThreshold": Double(r.appliedThreshold),
      "policyId": r.policyId,
      "report": reportJson(r.report),
    ]
  }

  static func liveness(_ r: LivenessResult) -> [String: Any] {
    [
      "decision": String(describing: r.decision),
      "live": r.live,
      "score": r.score,
      "appliedThreshold": Double(r.appliedThreshold),
      "policyId": r.policyId,
      "qualityScore": r.qualityScore,
      "report": reportJson(r.report),
    ]
  }

  static func idv(_ r: IdvCheckResult) -> [String: Any] {
    var out: [String: Any] = [
      "passed": r.passed,
      "report": reportJson(r.report),
    ]
    if let l = r.liveness { out["liveness"] = liveness(l) }
    if let v = r.verification { out["verification"] = verification(v) }
    return out
  }

  static func identification(_ r: IdentificationResult) -> [String: Any] {
    let candidates = r.candidates.map { c in
      [
        "subjectId": c.subjectId,
        "tag": c.tag,
        "similarity": Double(c.similarity),
      ] as [String: Any]
    }
    return [
      "candidates": candidates,
      "appliedThreshold": Double(r.appliedThreshold),
      "policyId": r.policyId,
      "gallerySize": r.gallerySize,
      "identified": r.identified,
      "report": reportJson(r.report),
    ]
  }

  static func activeState(_ state: ActiveLivenessState) -> [String: Any] {
    [
      "phase": String(describing: state.phase),
      "finished": state.isFinished,
      "guidance": String(describing: state.guidance),
      "challenge": state.current?.challenge.key,
      "progress": Double(state.progress),
    ]
  }

  static func activeResult(_ r: ActiveLivenessResult) -> [String: Any] {
    [
      "passed": r.passed,
      "failure": String(describing: r.failure),
      "passiveScore": r.passiveScore,
      "report": reportJson(r.report),
    ]
  }

  static func trackedFace(_ t: TrackedFace) -> [String: Any] {
    [
      "trackId": t.trackId,
      "name": t.name,
      "bounds": [
        "left": t.bounds.minX,
        "top": t.bounds.minY,
        "right": t.bounds.maxX,
        "bottom": t.bounds.maxY,
      ],
      "detectionConfidence": Double(t.detectionConfidence),
      "locked": t.locked,
    ]
  }

  static func trackCandidate(_ c: TrackCandidate) -> [String: Any] {
    ["trackId": c.trackId, "similarity": Double(c.similarity)]
  }

  static func loadGallery(json: String?, into gallery: FaceGallery) throws {
    gallery.clear()
    guard let json, let data = json.data(using: .utf8),
          let arr = try JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    else { return }
    for sub in arr {
      let id = sub["subjectId"] as? String ?? ""
      let tag = sub["tag"] as? String ?? ""
      let templatesJson = sub["templates"] as? [String] ?? []
      let templates = try templatesJson.map { try template(from: $0) }
      gallery.add(GallerySubject(subjectId: id, templates: templates, tag: tag))
    }
  }

  private static func reportJson(_ report: CallReport) -> String {
    (try? String(data: JSONEncoder().encode(CallReportCodable(report)), encoding: .utf8)) ?? report.headline
  }
}

private struct CallReportCodable: Encodable {
  let name: String
  let headline: String
  init(_ r: CallReport) {
    name = r.name
    headline = r.headline
  }
}