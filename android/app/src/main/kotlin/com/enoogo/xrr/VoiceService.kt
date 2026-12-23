package com.enoogo.xrr

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.content.pm.ServiceInfo

class VoiceService : Service(), RecognitionListener {
    private var recognizer: SpeechRecognizer? = null
    @Volatile private var stopped = false
    private val channel = "xrr_voice"

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(channel, "XRR 语音监听", NotificationManager.IMPORTANCE_LOW))
        val notification = Notification.Builder(this, channel)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle("AutoGLM XRR")
            .setContentText("正在监听唤醒词：${Assistant.config.optString("wakeWords", "你好小智")}")
            .setOngoing(true).build()
        if (Build.VERSION.SDK_INT >= 34) startForeground(9, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        else startForeground(9, notification)
        if (SpeechRecognizer.isRecognitionAvailable(this)) {
            recognizer = SpeechRecognizer.createSpeechRecognizer(this).also { it.setRecognitionListener(this) }
            listen()
        } else {
            Assistant.log("SpeechRecognizer unavailable")
            stopSelf()
        }
    }

    private fun listen() {
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }
        recognizer?.startListening(intent)
    }

    private fun restart() { android.os.Handler(mainLooper).postDelayed({ if (!stopped) listen() }, 700) }

    override fun onResults(results: android.os.Bundle?) {
        val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty().trim()
        val words = Assistant.config.optString("wakeWords", "你好小智").split(',').map { it.trim() }.filter { it.isNotEmpty() }
        val word = words.firstOrNull { text.contains(it, ignoreCase = true) }
        if (word != null) {
            val command = text.replace(word, "", ignoreCase = true).trim(' ', '，', ',', '。', '.', '！', '!')
            if (command.isNotEmpty()) {
                Assistant.log("wake word detected")
                Assistant.send(command, false)
            }
        }
        restart()
    }
    override fun onError(error: Int) { restart() }
    override fun onPartialResults(partialResults: android.os.Bundle?) {}
    override fun onReadyForSpeech(params: android.os.Bundle?) {}
    override fun onBeginningOfSpeech() {}
    override fun onRmsChanged(rmsdB: Float) {}
    override fun onBufferReceived(buffer: ByteArray?) {}
    override fun onEndOfSpeech() {}
    override fun onEvent(eventType: Int, params: android.os.Bundle?) {}

    override fun onDestroy() {
        stopped = true
        recognizer?.cancel(); recognizer?.destroy(); recognizer = null
        super.onDestroy()
    }
}
