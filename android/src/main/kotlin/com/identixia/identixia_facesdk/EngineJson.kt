package com.identixia.identixia_facesdk

import android.graphics.Rect
import android.util.Base64
import com.identixia.facesdk.engine.*
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.abs

internal object EngineJson {
    fun status(): Map<String, Any?> = mapOf(
        "status" to IdentixiaFaceSdk.status.value.name,
        "lastError" to IdentixiaFaceSdk.lastError.value,
    )

    fun license(): Map<String, Any?> {
        val l = IdentixiaFaceSdk.license.value
        return mapOf(
            "licensed" to l.licensed,
            "level" to l.level,
            "levelName" to l.levelName,
            "recognition" to l.recognition,
            "liveness" to l.liveness,
            "label" to l.label,
        )
    }

    fun capabilities(): Map<String, Any?> {
        val c = IdentixiaFaceSdk.capabilities()
        return mapOf(
            "detection" to c.detection,
            "recognition" to c.recognition,
            "passiveLiveness" to c.passiveLiveness,
            "tracking" to c.tracking,
            "activeLiveness" to c.activeLiveness,
        )
    }

    fun versionInfo(): Map<String, Any?> {
        val v = IdentixiaFaceSdk.versionInfo()
        return mapOf(
            "sdkVersion" to v.sdkVersion,
            "modelId" to v.modelId,
            "templateFormatVersion" to v.templateFormatVersion,
            "templateSizeBytes" to v.templateSizeBytes,
        )
    }

    fun observation(face: FaceObservation): Map<String, Any?> {
        val landmarks = JSONArray()
        val lm = face.landmarks
        var i = 0
        while (i + 1 < lm.size) {
            landmarks.put(JSONObject().put("x", lm[i].toDouble()).put("y", lm[i + 1].toDouble()))
            i += 2
        }
        return mapOf(
            "bounds" to rect(face.bounds),
            "detectionConfidence" to face.detectionConfidence.toDouble(),
            "yaw" to nanOr(face.pose.yaw),
            "pitch" to nanOr(face.pose.pitch),
            "roll" to nanOr(face.pose.roll),
            "age" to face.demographics.age,
            "genderLabel" to face.demographics.genderLabel,
            "livenessScore" to nanOr(face.livenessScore),
            "qualityScore" to nanOr(face.qualityScore),
            "landmarks" to landmarks,
        )
    }

    fun templateB64(template: FaceTemplate): String =
        Base64.encodeToString(FaceTemplateCodec.encode(template), Base64.NO_WRAP)

    fun templateFromB64(b64: String): FaceTemplate =
        FaceTemplateCodec.decode(Base64.decode(b64.trim(), Base64.DEFAULT))

    fun detectOptions(json: String?): DetectOptions {
        if (json.isNullOrBlank()) return DetectOptions.BOXES_ONLY
        val o = JSONObject(json)
        return DetectOptions(
            wantLiveness = o.optBoolean("wantLiveness"),
            wantQuality = o.optBoolean("wantQuality"),
            wantPose = o.optBoolean("wantPose"),
            wantDemographics = o.optBoolean("wantDemographics"),
            wantExpression = o.optBoolean("wantExpression"),
            wantLandmarks = o.optBoolean("wantLandmarks"),
        )
    }

    fun comparisonResult(r: ComparisonResult): Map<String, Any?> = mapOf(
        "decision" to r.decision.name,
        "similarityScore" to r.similarityScore.toDouble(),
        "appliedThreshold" to r.appliedThreshold.toDouble(),
        "policyId" to r.policyId,
        "report" to r.report.toJson(),
    )

    fun verificationResult(r: VerificationResult): Map<String, Any?> = mapOf(
        "decision" to r.decision.name,
        "matched" to r.matched,
        "similarityScore" to r.similarityScore.toDouble(),
        "appliedThreshold" to r.appliedThreshold.toDouble(),
        "policyId" to r.policyId,
        "report" to r.report.toJson(),
    )

    fun livenessResult(r: LivenessResult): Map<String, Any?> = mapOf(
        "decision" to r.decision.name,
        "live" to r.live,
        "score" to nanOr(r.score),
        "appliedThreshold" to r.appliedThreshold.toDouble(),
        "policyId" to r.policyId,
        "qualityScore" to nanOr(r.qualityScore),
        "report" to r.report.toJson(),
    )

    fun identificationResult(r: IdentificationResult): Map<String, Any?> {
        val candidates = JSONArray()
        for (c in r.candidates) {
            candidates.put(
                JSONObject()
                    .put("subjectId", c.subjectId)
                    .put("tag", c.tag)
                    .put("similarity", c.similarity.toDouble()),
            )
        }
        return mapOf(
            "candidates" to candidates,
            "appliedThreshold" to r.appliedThreshold.toDouble(),
            "policyId" to r.policyId,
            "gallerySize" to r.gallerySize,
            "identified" to r.identified,
            "report" to r.report.toJson(),
        )
    }

    fun idvResult(r: IdvCheckResult): Map<String, Any?> = mapOf(
        "passed" to r.passed,
        "liveness" to r.liveness?.let { livenessResult(it) },
        "verification" to r.verification?.let { verificationResult(it) },
        "report" to r.report.toJson(),
    )

    fun activeState(state: ActiveLivenessState): Map<String, Any?> {
        val challenge = state.current?.challenge?.key
        return mapOf(
            "phase" to state.phase.name,
            "finished" to state.isFinished,
            "guidance" to state.guidance.name,
            "challenge" to challenge,
            "progress" to state.progress.toDouble(),
        )
    }

    fun activeResult(result: ActiveLivenessResult): Map<String, Any?> = mapOf(
        "passed" to result.passed,
        "failure" to result.failure.name,
        "passiveScore" to nanOr(result.passiveScore),
        "report" to result.report.toJson(),
    )

    fun trackedFace(t: TrackedFace): Map<String, Any?> = mapOf(
        "trackId" to t.trackId,
        "name" to t.name,
        "bounds" to rect(t.bounds),
        "detectionConfidence" to t.detectionConfidence.toDouble(),
        "locked" to t.locked,
    )

    fun trackCandidate(c: TrackCandidate): Map<String, Any?> = mapOf(
        "trackId" to c.trackId,
        "similarity" to c.similarity.toDouble(),
    )

    private fun rect(r: Rect): Map<String, Int> = mapOf(
        "left" to r.left,
        "top" to r.top,
        "right" to r.right,
        "bottom" to r.bottom,
    )

    private fun nanOr(v: Float): Any =
        if (v.isNaN() || v.isInfinite()) JSONObject.NULL else v.toDouble()
}