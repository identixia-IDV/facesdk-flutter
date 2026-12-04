import Flutter
import Foundation
import IdentixiaFaceEngine
import IdentixiaFaceUI
import UIKit

/// Flutter channel `IdentixiaFaceSdk` → Face SDK 1.3.0 (`IdentixiaFaceEngine`).
public final class IdentixiaFaceSdkPlugin: NSObject, FlutterPlugin {
  private let queue = DispatchQueue(label: "com.identixia.facesdk.flutter.bridge", qos: .userInitiated)
  private var activeSessions: [String: ActiveLivenessSession] = [:]
  private var trackers: [String: FaceTrackingSession] = [:]
  private let gallery = FaceGallery()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "IdentixiaFaceSdk", binaryMessenger: registrar.messenger())
    let instance = IdentixiaFaceSdkPlugin()
  registrar.addMethodCallDelegate(instance, channel: channel)
  }

  /// Handled by presenting the SDK's own SwiftUI flow, not on the engine queue.
  private static let flowMethods: Set<String> = [
    "startCaptureFlow",
    "startLivenessFlow",
    "startActiveLivenessFlow",
    "startVerificationFlow",
  ]

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    // A ready-made UI flow is presented on the main actor and reports back later.
    if Self.flowMethods.contains(call.method) {
      Task { @MainActor in self.startFlow(call, result) }
      return
    }
    queue.async {
      do {
        switch call.method {
        case "initialize":
          let args = call.arguments as? [String: Any]
          let key = (args?["licenseKey"] as? String) ?? ""
          let threads = (args?["threadCount"] as? Int) ?? 0
          let status = DispatchQueue.main.sync {
            var sem = DispatchSemaphore(value: 0)
            var out: SdkStatus = .notInitialized
            Task {
              out = await IdentixiaFaceSdk.initialize(config: FaceSdkConfig(licenseKey: key, threadCount: threads))
              sem.signal()
            }
            sem.wait()
            return out
          }
          self.reply(result, EngineBridge.status().merging(["initialized": status == .ready]) { $1 })

        case "close":
          DispatchQueue.main.sync {
            var sem = DispatchSemaphore(value: 0)
            Task { await IdentixiaFaceSdk.close(); sem.signal() }
            sem.wait()
          }
          self.reply(result, nil)

        case "getStatus": self.reply(result, EngineBridge.status())
        case "getLicense": self.reply(result, EngineBridge.license())
        case "getCapabilities": self.reply(result, EngineBridge.capabilities())
        case "getVersionInfo": self.reply(result, EngineBridge.versionInfo())

        case "getMachineCode":
          let code = DispatchQueue.main.sync {
            var sem = DispatchSemaphore(value: 0)
            var out = ""
            Task { out = await IdentixiaFaceSdk.machineCode(); sem.signal() }
            sem.wait()
            return out
          }
          self.reply(result, code)

        case "detect", "detectLargest":
          let args = call.arguments as? [String: Any] ?? [:]
          let options = EngineBridge.detectOptions(args["options"] as? String)
          let faces = try self.detect(args: args, options: options)
          if call.method == "detectLargest" {
            self.reply(result, faces.first)
          } else {
            self.reply(result, faces)
          }

        case "extractTemplate":
          let args = call.arguments as? [String: Any] ?? [:]
          let faceIndex = args["faceIndex"] as? Int ?? 0
          let options = EngineBridge.detectOptions(args["options"] as? String)
          let image = try EngineBridge.openImage(args)
          defer { image.close() }
          let faces = try self.awaitThrow { try await FaceDetector.detect(image, options: options) }
          guard faceIndex < faces.count else { throw FaceSdkError(.invalidImage, "Face index out of range") }
          let template = try self.awaitThrow { try await FaceRecognizer.extractTemplate(image, face: faces[faceIndex]) }
          self.reply(result, EngineBridge.templateB64(template))

        case "compare":
          let args = call.arguments as? [String: Any] ?? [:]
          let probe = try EngineBridge.template(from: args["probeTemplate"] as? String ?? "")
          let ref = try EngineBridge.template(from: args["referenceTemplate"] as? String ?? "")
          let score = try self.awaitThrow { try await FaceRecognizer.compare(probe, ref) }
          self.reply(result, Double(score))

        case "verify":
          let args = call.arguments as? [String: Any] ?? [:]
          let threshold = Float(args["matchThreshold"] as? Double ?? 0.80)
          let reference = try EngineBridge.template(from: args["referenceTemplate"] as? String ?? "")
          let image = try EngineBridge.openImage(args, key: "probeImageBase64")
          defer { image.close() }
          let vr = try self.awaitThrow {
            try await FaceRecognizer.verify(image, against: reference, policy: VerificationPolicy(matchThreshold: threshold))
          }
          self.reply(result, EngineBridge.verification(vr))

        case "checkLiveness":
          let image = try EngineBridge.openImage(call.arguments as? [String: Any] ?? [:])
          defer { image.close() }
          let lr = try self.awaitThrow { try await PassiveLivenessEvaluator.evaluate(image) }
          self.reply(result, EngineBridge.liveness(lr))

        case "idvCheck":
          let args = call.arguments as? [String: Any] ?? [:]
          let threshold = Float(args["matchThreshold"] as? Double ?? 0.80)
          let requireLive = args["requireLiveness"] as? Bool ?? true
          let reference = try EngineBridge.template(from: args["referenceTemplate"] as? String ?? "")
          let image = try EngineBridge.openImage(args, key: "probeImageBase64")
          defer { image.close() }
          let idv = try self.awaitThrow {
            try await FaceIdvCheck.verifyAgainstTemplate(
              probeImage: image,
              reference: reference,
              verificationPolicy: VerificationPolicy(matchThreshold: threshold),
              requireLiveness: requireLive
            )
          }
          self.reply(result, EngineBridge.idv(idv))

        case "identify":
          let args = call.arguments as? [String: Any] ?? [:]
          let threshold = Float(args["matchThreshold"] as? Double ?? 0.80)
          let max = args["maxCandidates"] as? Int ?? 5
          try EngineBridge.loadGallery(json: args["gallery"] as? String, into: self.gallery)
          let image = try EngineBridge.openImage(args, key: "probeImageBase64")
          defer { image.close() }
          let ir = try self.awaitThrow {
            try await self.gallery.identify(probeImage: image, policy: VerificationPolicy(matchThreshold: threshold), maxCandidates: max)
          }
          self.reply(result, EngineBridge.identification(ir))

        case "activeLivenessStart":
          let id = UUID().uuidString
          let session = ActiveLivenessSession(policy: .default)
          session.start()
          self.activeSessions[id] = session
          self.reply(result, id)

        case "activeLivenessSubmitFrame":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let id = args["sessionId"] as? String, let session = self.activeSessions[id] else {
            throw FaceSdkError(.internalError, "Unknown active liveness session")
          }
          let image = try EngineBridge.openImage(args)
          defer { image.close() }
          let state = session.submit(image)
          self.reply(result, EngineBridge.activeState(state))

        case "activeLivenessCancel":
          let id = (call.arguments as? [String: Any])?["sessionId"] as? String ?? ""
          self.activeSessions.removeValue(forKey: id)?.cancel()
          self.reply(result, nil)

        case "activeLivenessGetState":
          let id = (call.arguments as? [String: Any])?["sessionId"] as? String ?? ""
          guard let session = self.activeSessions[id] else { throw FaceSdkError(.internalError, "Unknown session") }
          self.reply(result, EngineBridge.activeState(session.state))

        case "activeLivenessGetResult":
          let id = (call.arguments as? [String: Any])?["sessionId"] as? String ?? ""
          guard let session = self.activeSessions[id] else { throw FaceSdkError(.internalError, "Unknown session") }
          self.reply(result, EngineBridge.activeResult(session.result()))

        case "trackerCreate":
          guard let tracker = FaceTrackingSession.create() else {
            throw FaceSdkError(.notInitialized, "Could not create tracker")
          }
          let id = UUID().uuidString
          self.trackers[id] = tracker
          self.reply(result, id)

        case "trackerFeed":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let id = args["trackerId"] as? String, let tracker = self.trackers[id] else {
            throw FaceSdkError(.internalError, "Unknown tracker")
          }
          let image = try EngineBridge.openImage(args)
          defer { image.close() }
          let hits = tracker.feed(image)
          self.reply(result, hits.map(EngineBridge.trackedFace))

        case "trackerSetName":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let tracker = self.trackers[args["trackerId"] as? String ?? ""] else { throw FaceSdkError(.internalError, "Unknown tracker") }
          tracker.setName(Int64(args["trackId"] as? Int ?? 0), (args["name"] as? String) ?? "")
          self.reply(result, nil)

        case "trackerName":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let tracker = self.trackers[args["trackerId"] as? String ?? ""] else { throw FaceSdkError(.internalError, "Unknown tracker") }
          self.reply(result, tracker.name(Int64(args["trackId"] as? Int ?? 0)))

        case "trackerLock", "trackerUnlock", "trackerPurge":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let tracker = self.trackers[args["trackerId"] as? String ?? ""] else { throw FaceSdkError(.internalError, "Unknown tracker") }
          let trackId = Int64(args["trackId"] as? Int ?? 0)
          switch call.method {
          case "trackerLock": tracker.lock(trackId)
          case "trackerUnlock": tracker.unlock(trackId)
          default: tracker.purge(trackId)
          }
          self.reply(result, nil)

        case "trackerTemplateFor":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let tracker = self.trackers[args["trackerId"] as? String ?? ""] else { throw FaceSdkError(.internalError, "Unknown tracker") }
          let template = tracker.template(for: Int64(args["trackId"] as? Int ?? 0))
          self.reply(result, template.map(EngineBridge.templateB64) ?? "")

        case "trackerMatch":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let tracker = self.trackers[args["trackerId"] as? String ?? ""] else { throw FaceSdkError(.internalError, "Unknown tracker") }
          let template = try EngineBridge.template(from: args["template"] as? String ?? "")
          let threshold = Float(args["threshold"] as? Double ?? 0.8)
          let max = args["maxCount"] as? Int ?? 5
          let hits = tracker.match(template, maxCount: max, threshold: threshold)
          self.reply(result, hits.map(EngineBridge.trackCandidate))

        case "trackerSave":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let tracker = self.trackers[args["trackerId"] as? String ?? ""] else { throw FaceSdkError(.internalError, "Unknown tracker") }
          let path = args["filePath"] as? String ?? ""
          let ok = tracker.save(to: URL(fileURLWithPath: path))
          self.reply(result, ok)

        case "trackerLoad":
          let args = call.arguments as? [String: Any] ?? [:]
          guard let tracker = self.trackers[args["trackerId"] as? String ?? ""] else { throw FaceSdkError(.internalError, "Unknown tracker") }
          let code = tracker.load(from: URL(fileURLWithPath: args["filePath"] as? String ?? ""))
          self.reply(result, code)

        case "trackerClose":
          let id = (call.arguments as? [String: Any])?["trackerId"] as? String ?? ""
          self.trackers.removeValue(forKey: id)?.close()
          self.reply(result, nil)

        default:
          DispatchQueue.main.async { result(FlutterMethodNotImplemented) }
        }
      } catch {
        DispatchQueue.main.async { result(FlutterError(code: "E_ENGINE", message: error.localizedDescription, details: nil)) }
      }
    }
  }

  private func detect(args: [String: Any], options: DetectOptions) throws -> [[String: Any]] {
    let image = try EngineBridge.openImage(args)
    defer { image.close() }
    let faces = try awaitThrow { try await FaceDetector.detect(image, options: options) }
    return faces.map(EngineBridge.observation)
  }

  private func awaitThrow<T>(_ work: @escaping () async throws -> T) throws -> T {
    var out: Result<T, Error>?
    let sem = DispatchSemaphore(value: 0)
    Task {
      do { out = .success(try await work()) } catch { out = .failure(error) }
      sem.signal()
    }
    sem.wait()
    switch out {
    case .success(let v): return v
    case .failure(let e): throw e
    case .none: throw FaceSdkError(.internalError, "Engine call failed")
    }
  }

  // ---- ready-made native UI flows ---------------------------------------

  /// Present one of the SDK's ready-made flows. The SwiftUI screen lives in
  /// IdentixiaFaceUI, so Flutter shows exactly what the native sample shows.
  @MainActor
  private func startFlow(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let flow: String
    switch call.method {
    case "startLivenessFlow": flow = FaceFlowPresenter.liveness
    case "startActiveLivenessFlow": flow = FaceFlowPresenter.activeLiveness
    case "startVerificationFlow": flow = FaceFlowPresenter.verification
    default: flow = FaceFlowPresenter.capture
    }

    FaceFlowPresenter.present(
      flow: flow,
      argsJSON: Self.encodeArgs(call.arguments as? [String: Any])
    ) { json in
      result(Self.inlineCapturedImage(json))
    }
  }

  private static func encodeArgs(_ args: [String: Any]?) -> String? {
    guard
      let args,
      let data = try? JSONSerialization.data(withJSONObject: args),
      let json = String(data: data, encoding: .utf8)
    else { return nil }
    return json
  }

  /// The capture flow hands back a file path so a full-resolution frame never crosses the
  /// bridge as a string. Dart wants bytes, so swap it for base64 here and drop the file.
  private static func inlineCapturedImage(_ json: String) -> String {
    guard
      let data = json.data(using: .utf8),
      var object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      var value = object["value"] as? [String: Any],
      let path = value["imagePath"] as? String,
      let bytes = FileManager.default.contents(atPath: path)
    else { return json }

    value["imageBase64"] = bytes.base64EncodedString()
    value.removeValue(forKey: "imagePath")
    try? FileManager.default.removeItem(atPath: path)
    object["value"] = value

    guard
      let out = try? JSONSerialization.data(withJSONObject: object),
      let encoded = String(data: out, encoding: .utf8)
    else { return json }
    return encoded
  }

  private func reply(_ result: @escaping FlutterResult, _ value: Any?) {
    DispatchQueue.main.async { result(value) }
  }
}