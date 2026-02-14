package com.example.still_alive

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.system.Os
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.nexa.sdk.LlmWrapper
import com.nexa.sdk.NexaSdk
import com.nexa.sdk.bean.ChatMessage
import com.nexa.sdk.bean.GenerationConfig
import com.nexa.sdk.bean.LlmCreateInput
import com.nexa.sdk.bean.LlmStreamResult
import com.nexa.sdk.bean.ModelConfig
import com.nexa.sdk.bean.DeviceIdValue
import com.nexa.sdk.bean.SamplerConfig
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONObject
import java.io.File

// Data class for nexa.manifest
data class NexaManifestBean(
    val ModelName: String? = null,
    val ModelType: String? = null,
    val PluginId: String? = null,
    val MinSDKVersion: String? = null
)

class MainActivity : FlutterActivity() {

    private val channelName = "com.example.still_alive/nexa_sdk"
    private val eventChannelName = "com.example.still_alive/nexa_sdk_stream"

    private var generateEventSink: EventChannel.EventSink? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    // Cached LLM wrapper — loaded once, reused across recordings
    private var llmWrapper: LlmWrapper? = null
    private var llmModelPathLoaded: String? = null

    // Android native SpeechRecognizer for ASR
    private var speechRecognizer: SpeechRecognizer? = null
    private var asrDeferred: CompletableDeferred<String>? = null
    private var partialAsrResult: String = ""

    // Pending method channel result for permission request callback
    private var pendingAsrResult: MethodChannel.Result? = null

    companion object {
        private const val TAG = "MainActivity"
        private const val PLUGIN_ID = "npu"
        private const val PERMISSION_REQUEST_CODE = 1001

        // Valid emotion states the UI can display
        private val VALID_STATES = setOf("death", "sad", "vitality", "fighting", "heartbroken")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, eventChannelName).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                generateEventSink = events
            }

            override fun onCancel(arguments: Any?) {
                generateEventSink = null
            }
        })

        MethodChannel(messenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "init" -> handleInit(result)
                "startASR" -> handleStartASR(result)
                "cancelASR" -> handleCancelASR(result)
                "generate" -> handleGenerate(call.arguments as? Map<*, *>, result)
                else -> result.notImplemented()
            }
        }
    }

    // ──────────────────────────────────────────────────────────────────
    // SDK Init
    // ──────────────────────────────────────────────────────────────────

    private fun handleInit(result: MethodChannel.Result) {
        try {
            val nativeLibPath = applicationInfo.nativeLibraryDir
            Log.d(TAG, "nativeLibraryDir: $nativeLibPath")

            // Set NEXA_PLUGIN_PATH so the SDK can find plugin .so files
            Os.setenv("NEXA_PLUGIN_PATH", nativeLibPath, true)

            // ADSP_LIBRARY_PATH must point to directory containing QNN skel files
            // (they live alongside the other .so in the native lib dir)
            Os.setenv("ADSP_LIBRARY_PATH", nativeLibPath, true)

            NexaSdk.getInstance().init(this)
            result.success(null)
        } catch (e: Exception) {
            Log.e(TAG, "SDK init error", e)
            result.error("INIT_ERROR", e.message, null)
        }
    }

    // ──────────────────────────────────────────────────────────────────
    // Android Native ASR (SpeechRecognizer)
    // ──────────────────────────────────────────────────────────────────

    private fun handleStartASR(result: MethodChannel.Result) {
        // Check RECORD_AUDIO permission at runtime
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            Log.d(TAG, "RECORD_AUDIO not granted, requesting...")
            pendingAsrResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                PERMISSION_REQUEST_CODE
            )
            return
        }

        startAsrInternal(result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
            val pending = pendingAsrResult
            pendingAsrResult = null

            if (granted && pending != null) {
                startAsrInternal(pending)
            } else {
                pending?.error("PERMISSION_DENIED", "Microphone permission denied", null)
            }
        }
    }

    private fun startAsrInternal(result: MethodChannel.Result) {
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            Log.w(TAG, "SpeechRecognizer not available on this device")
            result.error("ASR_UNAVAILABLE", "Speech recognition not available", null)
            return
        }

        // Clean up any previous recognizer
        speechRecognizer?.destroy()
        partialAsrResult = ""
        asrDeferred = CompletableDeferred()

        speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this).apply {
            setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    Log.d(TAG, "ASR: ready for speech")
                }

                override fun onBeginningOfSpeech() {
                    Log.d(TAG, "ASR: speech started")
                }

                override fun onRmsChanged(rmsdB: Float) {}

                override fun onBufferReceived(buffer: ByteArray?) {}

                override fun onEndOfSpeech() {
                    Log.d(TAG, "ASR: end of speech detected")
                }

                override fun onError(error: Int) {
                    val errorMsg = when (error) {
                        SpeechRecognizer.ERROR_NO_MATCH -> "no speech detected"
                        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "speech timeout"
                        SpeechRecognizer.ERROR_AUDIO -> "audio error"
                        SpeechRecognizer.ERROR_CLIENT -> "client error"
                        SpeechRecognizer.ERROR_NETWORK -> "network error"
                        SpeechRecognizer.ERROR_SERVER -> "server error"
                        else -> "error code $error"
                    }
                    Log.w(TAG, "ASR error: $errorMsg")
                    // Complete with whatever partial result we have
                    asrDeferred?.takeIf { !it.isCompleted }?.complete(partialAsrResult)
                }

                override fun onResults(results: Bundle?) {
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val text = matches?.firstOrNull() ?: partialAsrResult
                    Log.d(TAG, "ASR final result: $text")
                    asrDeferred?.takeIf { !it.isCompleted }?.complete(text)
                }

                override fun onPartialResults(partialResults: Bundle?) {
                    val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val text = matches?.firstOrNull() ?: ""
                    if (text.isNotEmpty()) {
                        partialAsrResult = text
                        Log.d(TAG, "ASR partial: $text")
                    }
                }

                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
        }

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
        }

        speechRecognizer?.startListening(intent)
        Log.d(TAG, "ASR started listening")
        result.success(null)
    }

    /**
     * Cancel ASR without collecting results — used when recording is
     * cancelled early (e.g. user stopped before 3 seconds).
     */
    private fun handleCancelASR(result: MethodChannel.Result) {
        speechRecognizer?.cancel()
        speechRecognizer?.destroy()
        speechRecognizer = null
        asrDeferred?.takeIf { !it.isCompleted }?.complete("")
        asrDeferred = null
        partialAsrResult = ""
        Log.d(TAG, "ASR cancelled")
        result.success(null)
    }

    // ──────────────────────────────────────────────────────────────────
    // Generate: ASR transcription → LLM emotion analysis → stream result
    // ──────────────────────────────────────────────────────────────────

    private fun handleGenerate(args: Map<*, *>?, result: MethodChannel.Result) {
        val modelPath = args?.get("modelPath") as? String ?: ""
        val modelName = args?.get("modelName") as? String ?: ""
        val roleType = (args?.get("roleType") as? Number)?.toInt() ?: 0
        val systemPrompt = args?.get("systemPrompt") as? String ?: ""
        val sink = generateEventSink

        if (sink == null || modelPath.isEmpty() || modelName.isEmpty()) {
            result.error("INVALID_ARGS", "Missing required arguments or event listener", null)
            return
        }

        result.success(null)

        scope.launch {
            try {
                // Send initial "analyzing" state
                sendEvent(sink, "state", "analyzing")

                // ── Step 1: Stop ASR and collect transcription ──
                val transcription = collectAsrResult()
                Log.d(TAG, "Transcription: \"$transcription\"")

                if (transcription.isBlank()) {
                    Log.w(TAG, "No speech detected, sending fallback")
                    sendEvent(sink, "state", "sad")
                    sendEvent(sink, "message", "I couldn't hear you... try speaking a bit louder next time!")
                } else {
                    // ── Step 2: Ensure LLM model is loaded ──
                    val wrapper = getOrLoadLlm(modelPath, modelName)
                    if (wrapper == null) {
                        Log.e(TAG, "LLM model failed to load, using fallback")
                        sendFallbackResponse(sink, transcription)
                    } else {
                        // ── Step 3: Build prompt and run LLM ──
                        runLlmGeneration(wrapper, sink, transcription, roleType, systemPrompt)
                    }
                }

                // Single point: signal stream completion for ALL paths
                delay(100)
                runCatching { sink.success(null) }

            } catch (e: Exception) {
                Log.e(TAG, "Generate error", e)
                runCatching { sink.error("GENERATE_ERROR", e.message, null) }
            }
        }
    }

    /**
     * Run LLM generation: build prompt, stream tokens, parse STATE/MESSAGE.
     */
    private suspend fun runLlmGeneration(
        wrapper: LlmWrapper,
        sink: EventChannel.EventSink,
        transcription: String,
        roleType: Int,
        systemPrompt: String
    ) {
        val sysPrompt = buildSystemPrompt(roleType, systemPrompt)
        val messages = arrayOf(
            ChatMessage(role = "system", content = sysPrompt),
            ChatMessage(role = "user", content = transcription)
        )

        wrapper.applyChatTemplate(messages, null, false)
            .onSuccess { template ->
                Log.d(TAG, "Chat template applied, generating...")

                val config = GenerationConfig(
                    maxTokens = 2048
                    // SamplerConfig omitted — use bridge defaults (matches NexaDemo)
                )

                var fullResponse = ""
                var stateDetected = false
                var messageSent = ""

                try {
                    wrapper.generateStreamFlow(template.formattedText, config)
                        .collect { streamResult ->
                            when (streamResult) {
                                is LlmStreamResult.Token -> {
                                    fullResponse += streamResult.text

                                    // Try to detect STATE
                                    if (!stateDetected) {
                                        val state = parseState(fullResponse)
                                        if (state != null) {
                                            stateDetected = true
                                            Log.i(TAG, "STATE detected by LLM: '$state' (parsed from: '${fullResponse.take(100)}')")
                                            sendEvent(sink, "state", state)
                                        }
                                    }

                                    // Stream MESSAGE progressively
                                    val msg = parseMessage(fullResponse)
                                    if (msg != null && msg.length > messageSent.length) {
                                        messageSent = msg
                                        sendEvent(sink, "message", messageSent)
                                    }
                                }

                                is LlmStreamResult.Completed -> {
                                    Log.d(TAG, "LLM generation complete. Full: $fullResponse")
                                }

                                is LlmStreamResult.Error -> {
                                    Log.e(TAG, "LLM stream error", streamResult.throwable)
                                }
                            }
                        }
                } finally {
                    wrapper.reset()
                }

                // Fallback if LLM didn't follow the expected format
                if (!stateDetected) {
                    val fallbackState = inferStateFromText(fullResponse + " " + transcription)
                    Log.w(TAG, "STATE not found in LLM output, using keyword fallback: '$fallbackState' (response: '${fullResponse.take(200)}')")
                    sendEvent(sink, "state", fallbackState)
                }
                if (messageSent.isBlank()) {
                    val cleanMsg = fullResponse
                        .replace(Regex("STATE:\\s*\\w+\\s*"), "")
                        .replace(Regex("MESSAGE:\\s*"), "")
                        .trim()
                        .ifBlank { "I hear you! Keep going." }
                    sendEvent(sink, "message", cleanMsg)
                }
            }
            .onFailure { error ->
                Log.e(TAG, "applyChatTemplate failed", error)
                sendFallbackResponse(sink, transcription)
            }
    }

    // ──────────────────────────────────────────────────────────────────
    // Helper: Collect ASR transcription
    // ──────────────────────────────────────────────────────────────────

    private suspend fun collectAsrResult(): String {
        // Stop SpeechRecognizer on main thread — this triggers onResults
        withContext(Dispatchers.Main) {
            speechRecognizer?.stopListening()
        }

        // Wait up to 3 seconds for the final ASR result
        val text = withTimeoutOrNull(3000) {
            asrDeferred?.await()
        } ?: partialAsrResult

        // Clean up
        withContext(Dispatchers.Main) {
            speechRecognizer?.destroy()
            speechRecognizer = null
        }

        return text.trim()
    }

    // ──────────────────────────────────────────────────────────────────
    // Helper: Get or load LLM model (cached)
    // ──────────────────────────────────────────────────────────────────

    private suspend fun getOrLoadLlm(modelPath: String, modelName: String): LlmWrapper? {
        // Return cached wrapper if model path hasn't changed
        if (llmWrapper != null && llmModelPathLoaded == modelPath) {
            Log.d(TAG, "Using cached LLM wrapper")
            return llmWrapper
        }

        Log.d(TAG, "Loading LLM model from: $modelPath")

        // Read nexa.manifest for model name/plugin
        val manifestFile = File(modelPath, "nexa.manifest")
        val manifest = try {
            if (manifestFile.exists()) {
                val content = manifestFile.readText()
                val nameMatch = Regex(""""ModelName"\s*:\s*"([^"]+)"""").find(content)
                val pluginMatch = Regex(""""PluginId"\s*:\s*"([^"]+)"""").find(content)
                NexaManifestBean(
                    ModelName = nameMatch?.groupValues?.get(1),
                    PluginId = pluginMatch?.groupValues?.get(1)
                )
            } else null
        } catch (e: Exception) {
            Log.e(TAG, "Failed to read nexa.manifest", e)
            null
        }

        val actualModelName = manifest?.ModelName ?: modelName
        val actualPluginId = manifest?.PluginId ?: PLUGIN_ID

        Log.d(TAG, "  model_name: $actualModelName, plugin_id: $actualPluginId")

        val buildResult = LlmWrapper.builder()
            .llmCreateInput(
                LlmCreateInput(
                    model_name = actualModelName,
                    model_path = modelPath,
                    config = ModelConfig(
                        nCtx = 1024,
                        enable_thinking = false,
                        npu_lib_folder_path = applicationInfo.nativeLibraryDir,
                        npu_model_folder_path = modelPath
                    ),
                    plugin_id = actualPluginId,
                    device_id = DeviceIdValue.NPU.value
                )
            )
            .build()

        buildResult.onSuccess {
            Log.d(TAG, "LLM model loaded successfully")
            llmWrapper = it
            llmModelPathLoaded = modelPath
        }.onFailure { error ->
            Log.e(TAG, "Failed to load LLM model: ${error.message}", error)
        }

        return llmWrapper
    }

    // ──────────────────────────────────────────────────────────────────
    // Helper: Build system prompt based on role
    // ──────────────────────────────────────────────────────────────────

    private fun buildSystemPrompt(roleType: Int, customPrompt: String): String {
        val roleDescription = when (roleType) {
            0 -> "You are a sarcastic, witty friend who roasts people during their daily check-in. You're funny but not cruel."
            1 -> "You are a warm, caring friend who gently checks in on people. You're supportive, encouraging, and empathetic."
            2 -> if (customPrompt.isNotEmpty()) customPrompt
                 else "You are a friendly companion in a daily check-in app."
            else -> "You are a friendly companion in a daily check-in app."
        }

        return """$roleDescription

Based on what the user tells you, you must:
1. Classify their emotional state as EXACTLY one of: death, sad, vitality, fighting, heartbroken
2. Write a short response (1-2 sentences) in your style.

The emotional states mean:
- death: completely exhausted, burned out, done with everything
- sad: feeling down, blue, melancholic
- vitality: energetic, happy, feeling alive and great
- fighting: determined, struggling but pushing through challenges
- heartbroken: emotionally hurt, grieving, deeply disappointed

You MUST respond in exactly this format with no extra text before or after:
STATE: <emotion>
MESSAGE: <your response>"""
    }

    // ──────────────────────────────────────────────────────────────────
    // Helper: Parse LLM output for STATE and MESSAGE
    // ──────────────────────────────────────────────────────────────────

    private fun parseState(text: String): String? {
        val match = Regex("""STATE:\s*(\w+)""").find(text) ?: return null
        val state = match.groupValues[1].lowercase()
        return if (state in VALID_STATES) state else null
    }

    private fun parseMessage(text: String): String? {
        val match = Regex("""MESSAGE:\s*(.+)""", RegexOption.DOT_MATCHES_ALL).find(text) ?: return null
        val msg = match.groupValues[1].trim()
        return if (msg.isNotEmpty()) msg else null
    }

    /**
     * Fallback: infer emotional state from keywords when LLM doesn't follow the format.
     */
    private fun inferStateFromText(text: String): String {
        val lower = text.lowercase()
        return when {
            lower.containsAny("dead", "death", "exhausted", "burned out", "done", "dying", "kill me") -> "death"
            lower.containsAny("sad", "down", "depressed", "lonely", "cry", "crying", "unhappy", "miserable") -> "sad"
            lower.containsAny("broken", "heartbroken", "hurt", "betray", "miss you", "grief", "lost") -> "heartbroken"
            lower.containsAny("fight", "fighting", "push", "struggle", "keep going", "determined", "tough", "challenge") -> "fighting"
            lower.containsAny("great", "good", "happy", "alive", "energy", "amazing", "awesome", "fantastic", "love") -> "vitality"
            else -> "vitality" // optimistic default
        }
    }

    private fun String.containsAny(vararg keywords: String): Boolean =
        keywords.any { this.contains(it) }

    // ──────────────────────────────────────────────────────────────────
    // Helper: Send event to Flutter via EventSink
    // ──────────────────────────────────────────────────────────────────

    private fun sendEvent(sink: EventChannel.EventSink, type: String, value: String) {
        val json = JSONObject().apply {
            put("type", type)
            put("value", value)
        }
        runCatching { sink.success(json.toString()) }
    }

    // ──────────────────────────────────────────────────────────────────
    // Helper: Fallback response when LLM fails to load
    // ──────────────────────────────────────────────────────────────────

    private suspend fun sendFallbackResponse(sink: EventChannel.EventSink, transcription: String) {
        val state = inferStateFromText(transcription)
        Log.w(TAG, "LLM unavailable, using full fallback: state='$state' (transcription: '${transcription.take(100)}')")
        val messages = mapOf(
            "death" to "Sounds like you're running on empty. Hang in there!",
            "sad" to "It's okay to feel down sometimes. Tomorrow is a new day.",
            "vitality" to "You sound full of energy! Keep that vibe going!",
            "fighting" to "Keep pushing! You've got this!",
            "heartbroken" to "That sounds really tough. Take care of yourself."
        )
        val message = messages[state] ?: "I hear you!"

        sendEvent(sink, "state", state)

        // Stream message word by word for animation effect
        val words = message.split(" ")
        var accumulated = ""
        for (i in words.indices) {
            accumulated += if (i == 0) words[i] else " ${words[i]}"
            sendEvent(sink, "message", accumulated)
            delay(80)
        }
        // Note: caller is responsible for sending sink.success(null) to signal completion
    }

    override fun onDestroy() {
        speechRecognizer?.destroy()
        speechRecognizer = null
        llmWrapper?.destroy()
        llmWrapper = null
        super.onDestroy()
    }
}
