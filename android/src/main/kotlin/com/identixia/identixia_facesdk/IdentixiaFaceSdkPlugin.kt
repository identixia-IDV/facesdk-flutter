package com.identixia.identixia_facesdk

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Base64
import com.identixia.facesdk.engine.*
import com.identixia.facesdk.ui.flows.FaceFlowActivity
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import kotlinx.coroutines.runBlocking
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/** Flutter bindings for Identixia Face SDK 1.3.0 (`com.identixia.facesdk.engine`). */
class IdentixiaFaceSdkPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.ActivityResultListener {

    private companion object {
        const val FLOW_REQUEST = 0x1DEA

        /** Handled on the UI thread via an activity result, not the engine executor. */
        val FLOW_METHODS = setOf(
            "startCaptureFlow",
            "startLivenessFlow",
            "startActiveLivenessFlow",
            "startVerificationFlow",
        )
    }

    private lateinit var channel: MethodChannel
    private var appContext: Context? = null
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingFlowResult: MethodChannel.Result? = null
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private val activeSessions = mutableMapOf<String, ActiveLivenessSession>()
    private val trackers = mutableMapOf<String, FaceTrackingSession>()
    private val gallery = FaceGallery()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "IdentixiaFaceSdk")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        executor.execute {
            runBlocking { IdentixiaFaceSdk.close() }
            activeSessions.values.forEach { runCatching { it.cancel() } }
            trackers.values.forEach { runCatching { it.close() } }
            activeSessions.clear()
            trackers.clear()
        }
        appContext = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val ctx = appContext
        if (ctx == null) {
            result.error("E_CONTEXT", "Plugin not attached", null)
            return
        }
        // A ready-made UI flow is an activity: it must start on the UI thread and its
        // outcome arrives later in onActivityResult, so it never touches the executor.
        if (call.method in FLOW_METHODS) {
            startFlow(call, result)
            return
        }
        executor.execute {
            try {
                when (call.method) {
                    "initialize" -> {
                        val args = call.arguments as? Map<*, *>
                        val licenseKey = args?.get("licenseKey")?.toString().orEmpty()
                        val threadCount = (args?.get("threadCount") as? Number)?.toInt() ?: 0
                        val status = runBlocking {
                            IdentixiaFaceSdk.initialize(
                                ctx,
                                FaceSdkConfig(licenseKey = licenseKey, threadCount = threadCount),
                            )
                        }
                        success(result, EngineJson.status().plus("initialized" to (status == SdkStatus.READY)))
                    }

                    "close" -> {
                        runBlocking { IdentixiaFaceSdk.close() }
                        success(result, null)
                    }

                    "getStatus" -> success(result, EngineJson.status())
                    "getLicense" -> success(result, EngineJson.license())
                    "getCapabilities" -> success(result, EngineJson.capabilities())
                    "getVersionInfo" -> success(result, EngineJson.versionInfo())

                    "getMachineCode" -> {
                        val code = runBlocking { IdentixiaFaceSdk.machineCode(ctx) }
                        success(result, code)
                    }

                    "detect", "detectLargest" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val options = EngineJson.detectOptions(args["options"]?.toString())
                        val list = detectFaces(ctx, args, options)
                        if (call.method == "detectLargest") {
                            val first = list.firstOrNull()
                            success(result, first)
                        } else {
                            success(result, list)
                        }
                    }

                    "extractTemplate" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val faceIndex = (args["faceIndex"] as? Number)?.toInt() ?: 0
                        val options = EngineJson.detectOptions(args["options"]?.toString())
                        ImageLoader.open(ctx, args["imageBase64"]?.toString(), null).use { image ->
                            val faces = runBlocking { FaceDetector.detect(image, options) }
                            val face = faces.getOrNull(faceIndex)
                                ?: throw FaceSdkException(FaceSdkError.INVALID_IMAGE, "Face index out of range")
                            val template = runBlocking { FaceRecognizer.extractTemplate(image, face) }
                            success(result, EngineJson.templateB64(template))
                        }
                    }

                    "compare" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val probe = EngineJson.templateFromB64(args["probeTemplate"]?.toString().orEmpty())
                        val ref = EngineJson.templateFromB64(args["referenceTemplate"]?.toString().orEmpty())
                        val score = runBlocking { FaceRecognizer.compare(probe, ref) }
                        success(result, score.toDouble())
                    }

                    "verify" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val threshold = (args["matchThreshold"] as? Number)?.toFloat() ?: 0.80f
                        val reference = EngineJson.templateFromB64(args["referenceTemplate"]?.toString().orEmpty())
                        ImageLoader.open(ctx, args["probeImageBase64"]?.toString(), null).use { image ->
                            val vr = runBlocking {
                                FaceRecognizer.verify(
                                    probeImage = image,
                                    reference = reference,
                                    policy = VerificationPolicy(matchThreshold = threshold),
                                )
                            }
                            success(result, EngineJson.verificationResult(vr))
                        }
                    }

                    "checkLiveness" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        ImageLoader.open(ctx, args["imageBase64"]?.toString(), null).use { image ->
                            val lr = runBlocking { PassiveLivenessEvaluator.evaluate(image) }
                            success(result, EngineJson.livenessResult(lr))
                        }
                    }

                    "idvCheck" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val threshold = (args["matchThreshold"] as? Number)?.toFloat() ?: 0.80f
                        val requireLiveness = args["requireLiveness"] as? Boolean ?: true
                        val reference = EngineJson.templateFromB64(args["referenceTemplate"]?.toString().orEmpty())
                        ImageLoader.open(ctx, args["probeImageBase64"]?.toString(), null).use { image ->
                            val idv = runBlocking {
                                FaceIdvCheck.verifyAgainstTemplate(
                                    probeImage = image,
                                    reference = reference,
                                    verificationPolicy = VerificationPolicy(matchThreshold = threshold),
                                    requireLiveness = requireLiveness,
                                )
                            }
                            success(result, EngineJson.idvResult(idv))
                        }
                    }

                    "identify" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val threshold = (args["matchThreshold"] as? Number)?.toFloat() ?: 0.80f
                        val max = (args["maxCandidates"] as? Number)?.toInt() ?: 5
                        gallery.clear()
                        val subjects = JSONArray(args["gallery"]?.toString().orEmpty().ifBlank { "[]" })
                        for (i in 0 until subjects.length()) {
                            val sub = subjects.getJSONObject(i)
                            val id = sub.getString("subjectId")
                            val tag = sub.optString("tag", "")
                            val templates = mutableListOf<FaceTemplate>()
                            val arr = sub.optJSONArray("templates") ?: JSONArray()
                            for (t in 0 until arr.length()) {
                                templates += EngineJson.templateFromB64(arr.getString(t))
                            }
                            gallery.add(GallerySubject(id, templates, tag))
                        }
                        ImageLoader.open(ctx, args["probeImageBase64"]?.toString(), null).use { image ->
                            val ir = runBlocking {
                                gallery.identify(
                                    probeImage = image,
                                    policy = VerificationPolicy(matchThreshold = threshold),
                                    maxCandidates = max,
                                )
                            }
                            success(result, EngineJson.identificationResult(ir))
                        }
                    }

                    "activeLivenessStart" -> {
                        val id = UUID.randomUUID().toString()
                        val session = ActiveLivenessSession(ActiveLivenessPolicy.DEFAULT)
                        session.start()
                        activeSessions[id] = session
                        success(result, id)
                    }

                    "activeLivenessSubmitFrame" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val id = args["sessionId"]?.toString().orEmpty()
                        val session = activeSessions[id]
                            ?: throw IllegalStateException("Unknown active liveness session")
                        ImageLoader.open(ctx, args["imageBase64"]?.toString(), null).use { image ->
                            val state = session.submit(image)
                            success(result, EngineJson.activeState(state))
                        }
                    }

                    "activeLivenessCancel" -> {
                        val id = (call.arguments as? Map<*, *>)?.get("sessionId")?.toString().orEmpty()
                        activeSessions.remove(id)?.cancel()
                        success(result, null)
                    }

                    "activeLivenessGetState" -> {
                        val id = (call.arguments as? Map<*, *>)?.get("sessionId")?.toString().orEmpty()
                        val session = activeSessions[id]
                            ?: throw IllegalStateException("Unknown active liveness session")
                        success(result, EngineJson.activeState(session.state.value))
                    }

                    "activeLivenessGetResult" -> {
                        val id = (call.arguments as? Map<*, *>)?.get("sessionId")?.toString().orEmpty()
                        val session = activeSessions[id]
                            ?: throw IllegalStateException("Unknown active liveness session")
                        success(result, EngineJson.activeResult(session.result()))
                    }

                    "trackerCreate" -> {
                        val tracker = FaceTrackingSession.create()
                            ?: throw IllegalStateException("Could not create tracker")
                        val id = UUID.randomUUID().toString()
                        trackers[id] = tracker
                        success(result, id)
                    }

                    "trackerFeed" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val id = args["trackerId"]?.toString().orEmpty()
                        val tracker = trackers[id] ?: throw IllegalStateException("Unknown tracker")
                        ImageLoader.open(ctx, args["imageBase64"]?.toString(), null).use { image ->
                            val hits = tracker.feed(image)
                            success(result, hits.map(EngineJson::trackedFace))
                        }
                    }

                    "trackerSetName" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val tracker = trackers[args["trackerId"]?.toString().orEmpty()]
                            ?: throw IllegalStateException("Unknown tracker")
                        tracker.setName(
                            (args["trackId"] as Number).toLong(),
                            args["name"]?.toString().orEmpty(),
                        )
                        success(result, null)
                    }

                    "trackerName" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val tracker = trackers[args["trackerId"]?.toString().orEmpty()]
                            ?: throw IllegalStateException("Unknown tracker")
                        val name = tracker.name((args["trackId"] as Number).toLong())
                        success(result, name)
                    }

                    "trackerLock" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        trackers[args["trackerId"]?.toString().orEmpty()]
                            ?.lock((args["trackId"] as Number).toLong())
                        success(result, null)
                    }

                    "trackerUnlock" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        trackers[args["trackerId"]?.toString().orEmpty()]
                            ?.unlock((args["trackId"] as Number).toLong())
                        success(result, null)
                    }

                    "trackerPurge" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        trackers[args["trackerId"]?.toString().orEmpty()]
                            ?.purge((args["trackId"] as Number).toLong())
                        success(result, null)
                    }

                    "trackerTemplateFor" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val tracker = trackers[args["trackerId"]?.toString().orEmpty()]
                            ?: throw IllegalStateException("Unknown tracker")
                        val template = tracker.templateFor((args["trackId"] as Number).toLong())
                        success(result, template?.let(EngineJson::templateB64).orEmpty())
                    }

                    "trackerMatch" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val tracker = trackers[args["trackerId"]?.toString().orEmpty()]
                            ?: throw IllegalStateException("Unknown tracker")
                        val template = EngineJson.templateFromB64(args["template"]?.toString().orEmpty())
                        val threshold = (args["threshold"] as? Number)?.toFloat() ?: 0.8f
                        val max = (args["maxCount"] as? Number)?.toInt() ?: 5
                        val hits = tracker.match(template, maxCount = max, threshold = threshold)
                        success(result, hits.map(EngineJson::trackCandidate))
                    }

                    "trackerSave" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val tracker = trackers[args["trackerId"]?.toString().orEmpty()]
                            ?: throw IllegalStateException("Unknown tracker")
                        val path = args["filePath"]?.toString().orEmpty()
                        val ok = tracker.save(File(path))
                        success(result, ok)
                    }

                    "trackerLoad" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                        val tracker = trackers[args["trackerId"]?.toString().orEmpty()]
                            ?: throw IllegalStateException("Unknown tracker")
                        val code = tracker.load(File(args["filePath"]?.toString().orEmpty()))
                        success(result, code)
                    }

                    "trackerClose" -> {
                        val id = (call.arguments as? Map<*, *>)?.get("trackerId")?.toString().orEmpty()
                        trackers.remove(id)?.close()
                        success(result, null)
                    }

                    else -> mainHandler.post {
                        result.notImplemented()
                    }
                }
            } catch (t: Throwable) {
                error(result, "E_ENGINE", t.message ?: t.toString())
            }
        }
    }

    private fun detectFaces(
        ctx: Context,
        args: Map<*, *>,
        options: DetectOptions,
    ): List<Map<String, Any?>> {
        ImageLoader.open(ctx, args["imageBase64"]?.toString(), null).use { image ->
            val faces = runBlocking { FaceDetector.detect(image, options) }
            return faces.map(EngineJson::observation)
        }
    }

    // ---- ready-made native UI flows ---------------------------------------

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        activity = binding.activity
        binding.addActivityResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = detachActivity()

    override fun onDetachedFromActivity() = detachActivity()

    private fun detachActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        activity = null
    }

    /**
     * Launch one of the SDK's ready-made flows. The Compose UI lives in facesdk-ui, so
     * Flutter shows exactly the screen the native sample shows.
     */
    private fun startFlow(call: MethodCall, result: MethodChannel.Result) {
        val host = activity
        if (host == null) {
            result.error("E_NO_ACTIVITY", "A native UI flow needs a foreground activity", null)
            return
        }
        if (pendingFlowResult != null) {
            result.error("E_FLOW_BUSY", "Another flow is already running", null)
            return
        }

        val flow = when (call.method) {
            "startLivenessFlow" -> FaceFlowActivity.FLOW_LIVENESS
            "startActiveLivenessFlow" -> FaceFlowActivity.FLOW_ACTIVE_LIVENESS
            "startVerificationFlow" -> FaceFlowActivity.FLOW_VERIFICATION
            else -> FaceFlowActivity.FLOW_CAPTURE
        }

        pendingFlowResult = result
        mainHandler.post {
            runCatching {
                host.startActivityForResult(
                    FaceFlowActivity.intent(host, flow, flowArgs(call)),
                    FLOW_REQUEST,
                )
            }.onFailure {
                pendingFlowResult = null
                result.error("E_FLOW", it.message ?: "Could not start the flow", null)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != FLOW_REQUEST) return false
        val pending = pendingFlowResult ?: return true
        pendingFlowResult = null

        val raw = data?.getStringExtra(FaceFlowActivity.EXTRA_OUTCOME)
        val payload = if (raw.isNullOrBlank()) {
            JSONObject().put("status", "cancelled").toString()
        } else {
            runCatching { inlineCapturedImage(raw) }.getOrDefault(raw)
        }
        success(pending, payload)
        return true
    }

    private fun flowArgs(call: MethodCall): String {
        val obj = JSONObject()
        (call.arguments as? Map<*, *>)?.forEach { (key, value) ->
            if (key != null && value != null) obj.put(key.toString(), value)
        }
        return obj.toString()
    }

    /**
     * The capture flow hands back a file path so a full-resolution frame never crosses a
     * Binder transaction. Dart wants bytes, so swap it for base64 here and drop the file.
     */
    private fun inlineCapturedImage(outcomeJson: String): String {
        val obj = JSONObject(outcomeJson)
        val value = obj.optJSONObject("value") ?: return outcomeJson
        val path = value.optString("imagePath", "")
        if (path.isBlank()) return outcomeJson
        val file = File(path)
        if (!file.exists()) return outcomeJson
        value.put("imageBase64", Base64.encodeToString(file.readBytes(), Base64.NO_WRAP))
        value.remove("imagePath")
        file.delete()
        return obj.put("value", value).toString()
    }

    private fun success(result: MethodChannel.Result, value: Any?) {
        mainHandler.post { result.success(value) }
    }

    private fun error(result: MethodChannel.Result, code: String, message: String?) {
        mainHandler.post { result.error(code, message, null) }
    }
}