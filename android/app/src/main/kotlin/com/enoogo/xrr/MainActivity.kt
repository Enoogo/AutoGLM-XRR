package com.enoogo.xrr

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.RecognizerIntent
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.net.URL
import java.security.KeyStore
import java.util.UUID
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.net.ssl.HttpsURLConnection

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private val voiceRequestCode = 7351

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        Assistant.init(applicationContext)
        val link = MethodChannel(engine.dartExecutor.binaryMessenger, "com.enoogo.xrr/assistant")
        channel = link
        Assistant.channel = link
        link.setMethodCallHandler { call, result ->
            try {
                val data = call.arguments as? Map<*, *> ?: emptyMap<Any,Any>()
                when (call.method) {
                    "snapshot" -> result.success(Assistant.snapshot())
                    "save" -> {
                        Assistant.configure(data)
                        if (!Assistant.isEnabled("overlay")) stopService(Intent(this, Overlay::class.java))
                        val voice = Intent(this, VoiceService::class.java)
                        if (Assistant.config.optBoolean("continuousListening")) {
                            if (Build.VERSION.SDK_INT >= 26) startForegroundService(voice) else startService(voice)
                        } else stopService(voice)
                        result.success(null)
                    }
                    "send" -> {
                        Assistant.send(data["question"] as String, data["fresh"] == true)
                        result.success(Assistant.state())
                    }
                    "pause" -> { Assistant.pause(); result.success(Assistant.state()) }
                    "stop" -> { Assistant.stop(); result.success(Assistant.state()) }
                    "reset" -> { Assistant.reset(); result.success(Assistant.state()) }
                    "clear" -> { Assistant.clear(); result.success(null) }
                    "clearAllData" -> {
                        Assistant.clearAllData()
                        stopService(Intent(this, Overlay::class.java))
                        stopService(Intent(this, VoiceService::class.java))
                        result.success(null)
                    }
                    "getLogs" -> result.success(Assistant.logs())
                    "clearLogs" -> { Assistant.clearLogs(); result.success(null) }
                    "testConnection" -> Assistant.testConnection { message -> result.success(message) }
                    "saveProfile" -> { Assistant.saveList("profiles", data); result.success(Assistant.snapshot()) }
                    "deleteProfile" -> { Assistant.deleteList("profiles", data["id"]?.toString()); result.success(Assistant.snapshot()) }
                    "saveTemplate" -> { Assistant.saveList("templates", data); result.success(Assistant.snapshot()) }
                    "deleteTemplate" -> { Assistant.deleteList("templates", data["id"]?.toString()); result.success(Assistant.snapshot()) }
                    "shareText" -> {
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, data["text"]?.toString().orEmpty())
                        }
                        startActivity(Intent.createChooser(intent, "分享 XRR 回答"))
                        result.success(null)
                    }
                    "voice" -> {
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
                            putExtra(RecognizerIntent.EXTRA_PROMPT, "请说出问题")
                        }
                        startActivityForResult(intent, voiceRequestCode)
                        result.success(true)
                    }
                    "voiceStop" -> result.success(null)
                    "floating" -> {
                        if (!Assistant.isEnabled("overlay")) {
                            result.error("mode", "悬浮窗模式未启用，请先在设置中开启。", null)
                            return@setMethodCallHandler
                        }
                        val overlay = Intent(this, Overlay::class.java)
                        if (Assistant.floating) {
                            stopService(overlay)
                        } else if (!Settings.canDrawOverlays(this)) {
                            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
                        } else {
                            if (Build.VERSION.SDK_INT >= 26) startForegroundService(overlay) else startService(overlay)
                        }
                        result.success(null)
                    }
                    "settings" -> {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("native", if(e is IllegalArgumentException) e.message else "请检查系统权限与连接设置。", null)
            }
        }
    }

    override fun cleanUpFlutterEngine(engine: FlutterEngine) {
        if (Assistant.channel === channel) Assistant.channel = null
        channel?.setMethodCallHandler(null)
        super.cleanUpFlutterEngine(engine)
    }

    @Deprecated("Android activity result compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != voiceRequestCode) return
        if (resultCode == RESULT_OK) {
            val text = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            if (!text.isNullOrBlank()) channel?.invokeMethod("voiceResult", text)
            else channel?.invokeMethod("voiceError", "没有识别到文字")
        } else {
            channel?.invokeMethod("voiceError", "语音输入已取消")
        }
    }
}

private object Secrets {
    private const val ALIAS = "XRR.model.key"
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        return generator.generateKey()
    }
    fun seal(text: String): String {
        if (text.isEmpty()) return ""
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        return Base64.encodeToString(cipher.iv + cipher.doFinal(text.toByteArray()), Base64.NO_WRAP)
    }
    fun open(text: String): String {
        if (text.isEmpty()) return ""
        val raw = Base64.decode(text, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, raw, 0, 12))
        return String(cipher.doFinal(raw,12,raw.size-12), Charsets.UTF_8)
    }
}

object Assistant {
    private val main = Handler(Looper.getMainLooper())
    private val pool = Executors.newCachedThreadPool()
    private lateinit var app: Context
    private val prefs get() = app.getSharedPreferences("xrr", Context.MODE_PRIVATE)
    var channel: MethodChannel? = null
    var overlayUpdate: (() -> Unit)? = null
    var floating = false
    var notice = ""
    private var item = JSONObject()
    private var freeze: String? = null
    private val past = mutableListOf<Pair<String,String>>()
    private var task: Work? = null
    private class Work {
        @Volatile var cancelled = false
        @Volatile var connection: HttpsURLConnection? = null
    }
    var config = JSONObject().put("url","https://api.openai.com/v1").put("model","gpt-4o-mini")
        .put("prompt","请用用户所用的语言回答。先给结论，再解释要点。")
        .put("mode","overlay").put("modes", JSONArray().put("overlay").put("app"))
        .put("demo",true).put("history",true).put("slowMode",false).put("concealOverlay",false)
        .put("maxTokens", JSONObject.NULL).put("temperature", JSONObject.NULL).put("topP", JSONObject.NULL)
        .put("continuousListening",false).put("wakeWords","你好小智").put("historyLimit",40).put("contextTurns",4).put("timeoutSeconds",90).put("appFont",17).put("voiceAutoSend",false)
    private fun nativeValue(value: Any?): Any? = when (value) {
        is JSONArray -> (0 until value.length()).map { nativeValue(value.opt(it)) }
        is JSONObject -> value.keys().asSequence().associateWith { nativeValue(value.opt(it)) }
        JSONObject.NULL -> null
        else -> value
    }
    private fun JSONObject.fields() = keys().asSequence().associateWith { nativeValue(opt(it)) }
    private fun archive() = JSONArray(prefs.getString("turns","[]") ?: "[]")
    private fun trimArchive() {
        val limit = config.optInt("historyLimit", 40).coerceIn(1, 200)
        val entries = archive()
        if (entries.length() <= limit) return
        val trimmed = JSONArray()
        for (i in 0 until limit) trimmed.put(entries.get(i))
        prefs.edit().putString("turns", trimmed.toString()).apply()
    }
    fun log(message: String) {
        val line = "[${System.currentTimeMillis()}] ${message.take(500)}\n"
        val old = prefs.getString("logs", "") ?: ""
        prefs.edit().putString("logs", (old + line).takeLast(100_000)).apply()
    }
    fun logs(): String = prefs.getString("logs", "") ?: ""
    fun clearLogs() { prefs.edit().remove("logs").apply() }
    private fun applyModelOptions(body: JSONObject, params: JSONObject) {
        if (params.has("maxTokens") && !params.isNull("maxTokens")) body.put("max_tokens", params.optInt("maxTokens"))
        if (params.has("temperature") && !params.isNull("temperature")) body.put("temperature", params.optDouble("temperature"))
        if (params.has("topP") && !params.isNull("topP")) body.put("top_p", params.optDouble("topP"))
    }
    fun overlayPosition(): Pair<Int,Int>? {
        if (!prefs.contains("overlayX") || !prefs.contains("overlayY")) return null
        return prefs.getInt("overlayX", 12) to prefs.getInt("overlayY", 84)
    }
    fun saveOverlayPosition(x: Int, y: Int) {
        prefs.edit().putInt("overlayX", x).putInt("overlayY", y).apply()
    }
    fun testConnection(callback: (String) -> Unit) {
        if (config.optBoolean("demo", true)) { callback("当前为离线演示，没有发送网络请求。"); return }
        val params = config
        val secret = prefs.getString("secret", "").orEmpty()
        pool.execute {
            val message = try {
                val base = params.getString("url").trimEnd('/')
                val endpoint = if (base.endsWith("/chat/completions")) base else "$base/chat/completions"
                val connection = URL(endpoint).openConnection() as HttpsURLConnection
                connection.instanceFollowRedirects = false
                val timeout = params.optInt("timeoutSeconds", 90).coerceIn(10, 600) * 1000
                connection.connectTimeout = minOf(20_000, timeout); connection.readTimeout = timeout
                connection.doOutput = true; connection.requestMethod = "POST"
                connection.setRequestProperty("Content-Type", "application/json")
                val key = Secrets.open(secret)
                if (key.isNotEmpty()) connection.setRequestProperty("Authorization", "Bearer $key")
                val body = JSONObject().put("model", params.getString("model"))
                    .put("messages", JSONArray().put(JSONObject().put("role", "user").put("content", "Hi")))
                    .put("stream", false)
                applyModelOptions(body, params)
                connection.outputStream.use { it.write(body.toString().toByteArray()) }
                val code = connection.responseCode
                connection.disconnect()
                if (code in 200..299) "连接成功（HTTP $code）" else "服务返回 HTTP $code"
            } catch (_: Exception) { "连接失败，请检查地址、模型、密钥和网络。" }
            main.post { callback(message) }
        }
    }
    private fun storedList(key: String): List<Map<String, Any?>> {
        val array = JSONArray(prefs.getString(key, "[]") ?: "[]")
        return (0 until array.length()).mapNotNull { index ->
            val row = array.optJSONObject(index) ?: return@mapNotNull null
            row.keys().asSequence().associateWith { nativeValue(row.opt(it)) }
        }
    }
    fun saveList(key: String, data: Map<*, *>) {
        val id = data["id"]?.toString()?.ifBlank { UUID.randomUUID().toString() } ?: UUID.randomUUID().toString()
        val array = JSONArray(prefs.getString(key, "[]") ?: "[]")
        val next = JSONArray()
        for (index in 0 until array.length()) {
            val row = array.optJSONObject(index) ?: continue
            if (row.optString("id") != id) next.put(row)
        }
        next.put(JSONObject(data.mapKeys { it.key.toString() }.mapValues { it.value ?: JSONObject.NULL }).put("id", id))
        prefs.edit().putString(key, next.toString()).apply()
    }
    fun deleteList(key: String, id: String?) {
        if (id.isNullOrBlank()) return
        val array = JSONArray(prefs.getString(key, "[]") ?: "[]")
        val next = JSONArray()
        for (index in 0 until array.length()) {
            val row = array.optJSONObject(index) ?: continue
            if (row.optString("id") != id) next.put(row)
        }
        prefs.edit().putString(key, next.toString()).apply()
    }
    val busy get() = task != null
    val paused get() = freeze != null
    val answer get() = freeze ?: item.optString("answer")
    val error get() = item.optString("error")
    val status get() = item.optString("status")
    val question get() = item.optString("question")

    fun init(context: Context) {
        if (::app.isInitialized) return
        app = context.applicationContext
        prefs.getString("config",null)?.let { config=JSONObject(it) }
    }
    fun state() = mapOf("floating" to floating,"notice" to notice,
        "current" to (item.fields() + mapOf("paused" to paused,"answer" to answer)))
    fun snapshot(): Map<String,Any> {
        val entries = archive()
        return state() + mapOf("config" to (config.fields() + ("hasKey" to !prefs.getString("secret","").isNullOrEmpty())),
            "ios" to false,
            "profiles" to storedList("profiles"),
            "templates" to storedList("templates"),
            "turns" to (0 until entries.length()).map { entries.getJSONObject(it).fields() })
    }
    fun isEnabled(key: String): Boolean {
        val modes = config.optJSONArray("modes")
        if (modes != null) return (0 until modes.length()).any { modes.optString(it) == key }
        return config.optString("mode") == key
    }
    fun notifyViews() {
        channel?.invokeMethod("update", state())
        overlayUpdate?.invoke()
    }
    fun configure(data: Map<*, *>) {
        val old = config
        val next=JSONObject()
        for(k in listOf("mode","url","prompt","model","demo","history","slowMode","concealOverlay","continuousListening","wakeWords","maxTokens","temperature","topP","historyLimit","contextTurns","timeoutSeconds","appFont","voiceAutoSend")) next.put(k,data[k])
        val requested = (data["modes"] as? List<*>)?.map { it.toString() }?.distinct()
            ?.filter { it in listOf("app", "overlay") }.orEmpty()
        val modes = if (requested.isEmpty()) listOf(data["mode"]?.toString() ?: "app") else requested
        next.put("modes", JSONArray(modes))
        if (!modes.contains(next.optString("mode"))) next.put("mode", modes.first())
        val address=Uri.parse(next.getString("url"))
        require(address.scheme=="https" && !address.host.isNullOrEmpty() && address.userInfo==null && address.query==null && address.fragment==null) { "API 地址必须使用 HTTPS。" }
        val secret=(data["key"] as? String).orEmpty().trim()
        val change=old.optString("url")!=next.optString("url") || data["clearKey"]==true || secret.isNotEmpty()
        val edit=prefs.edit().putString("config",next.toString())
        if(change)edit.putString("secret",Secrets.seal(secret))
        if(!next.optBoolean("history"))edit.remove("turns")
        config=next
        edit.apply()
        trimArchive()
        val contextLimit = next.optInt("contextTurns", 4).coerceIn(0, 8)
        while (past.size > contextLimit) past.removeAt(0)
        if(change||listOf("model","demo","prompt").any{old.opt(it)!=next.opt(it)})reset()
    }
    fun pause() { freeze=if(paused)null else answer;notifyViews() }
    fun stop() {
        val work=task?:return
        work.cancelled=true
        pool.execute { work.connection?.disconnect() }
        finish(work,"stopped")
        log("stopped request ${work.hashCode()}")
    }
    fun reset() { stop();past.clear();item=JSONObject();freeze=null;notifyViews() }
    fun clear() { reset();prefs.edit().remove("turns").apply() }
    fun clearAllData() {
        reset()
        prefs.edit().clear().apply()
        config = JSONObject().put("url","https://api.openai.com/v1").put("model","gpt-4o-mini")
            .put("prompt","请用用户所用的语言回答。先给结论，再解释要点。").put("mode","overlay")
            .put("modes",JSONArray().put("overlay").put("app")).put("demo",true).put("history",true)
            .put("slowMode",false).put("concealOverlay",false).put("continuousListening",false)
            .put("wakeWords","你好小智").put("historyLimit",40).put("contextTurns",4).put("timeoutSeconds",90).put("appFont",17)
            .put("voiceAutoSend",false).put("maxTokens",JSONObject.NULL)
            .put("temperature",JSONObject.NULL).put("topP",JSONObject.NULL)
        notifyViews()
    }
    private fun finish(work:Work, phase:String, message:String="") {
        if(work !== task)return
        task=null
        item.put("status",phase).put("error",message)
        if(phase=="done"){
            past.add(question to item.optString("answer").take(6000))
            val limit=config.optInt("contextTurns",4).coerceIn(0,8)
            while(past.size>limit)past.removeAt(0)
        } else freeze=null
        if(config.optBoolean("history",true)&&item.optString("answer").isNotEmpty()){
            val entries=archive()
            val next=JSONArray().put(item)
            val limit=config.optInt("historyLimit",40).coerceIn(1,200)
            for(i in 0 until minOf(limit-1,entries.length()))next.put(entries.get(i))
            prefs.edit().putString("turns",next.toString()).apply()
        }
        notifyViews()
    }
    fun send(input:String,fresh:Boolean=false) {
        val q=input.trim()
        require(q.isNotEmpty() && q.length<=16000) {"请输入 1 到 16000 字的问题。"}
        stop()
        if(fresh)past.clear()
        freeze=null
        val request=Work()
        task=request
        val params=config
        val sealedKey=prefs.getString("secret","").orEmpty()
        val messages=JSONArray()
        fun row(role:String,text:String) { if(text.isNotEmpty())messages.put(JSONObject().put("role",role).put("content",text)) }
        row("system",params.optString("prompt"))
        past.forEach { row("user",it.first);row("assistant",it.second) }
        row("user",q)
        item=JSONObject().put("question",q).put("answer","").put("time",System.currentTimeMillis())
            .put("id",UUID.randomUUID().toString()).put("status","streaming")
        log("started request model=${params.optString("model")} demo=${params.optBoolean("demo")}")
        notifyViews()
        pool.execute {
            val text=StringBuilder()
            var last=0L
            fun append(chunk:String) {
                if(request.cancelled)return
                text.append(chunk)
                if(text.length>150000)throw IllegalStateException()
                val now=System.currentTimeMillis()
                if(now-last<80)return
                last=now
                val snapshot=text.toString()
                main.post { if(task===request){item.put("answer",snapshot);notifyViews()} }
            }
            try {
                if(params.optBoolean("demo",true)) {
                    for(c in "这是离线演示，没有发送网络请求。\n\n你问的是「${q.take(70)}」。\n\n可以暂停阅读、停止生成或直接发送新问题。关闭演示并配置模型即可获得真实回答。"){
                        if(request.cancelled)break
                        Thread.sleep(65); append(c.toString())
                    }
                } else {
                    val base=params.getString("url").trimEnd('/')
                    val url=if(base.endsWith("/chat/completions"))base else "$base/chat/completions"
                    val conn=URL(url).openConnection() as HttpsURLConnection
                    request.connection=conn
                    if(request.cancelled)return@execute
                    conn.instanceFollowRedirects=false
                    conn.doOutput=true
                    conn.requestMethod="POST"
                    val timeout=params.optInt("timeoutSeconds",90).coerceIn(10,600)*1000
                    conn.connectTimeout=minOf(20000,timeout);conn.readTimeout=timeout
                    conn.setRequestProperty("Content-Type","application/json")
                    conn.setRequestProperty("Accept","text/event-stream")
                    val key=Secrets.open(sealedKey)
                    if(key.isNotEmpty())conn.setRequestProperty("Authorization","Bearer $key")
                    val body=JSONObject().put("model",params.getString("model")).put("messages",messages).put("stream",true)
                    applyModelOptions(body, params)
                    val lower=params.optString("model").lowercase()
                    if(params.optBoolean("slowMode") && (lower.contains("deepseek-flash") || lower.contains("deepseek-v4-flash"))) {
                        body.put("thinking", JSONObject().put("type", "enabled"))
                        body.put("reasoning_effort", "max")
                    }
                    conn.outputStream.use { it.write(body.toString().toByteArray()) }
                    val code=conn.responseCode
                    if(code !in 200..299){
                        main.post { finish(request,"failed","HTTP $code · 请核对地址、模型、密钥或用量。") }
                        return@execute
                    }
                    conn.inputStream.bufferedReader(Charsets.UTF_8).use { reader ->
                        val raw=StringBuilder()
                        var sse=false
                        while(!request.cancelled) {
                            val line=reader.readLine()?:break
                            if(line.startsWith("data:")){
                                sse=true
                                val payload=line.substring(5).trim()
                                if(payload=="[DONE]")break
                                if(payload.isEmpty())continue
                                val delta=JSONObject(payload).optJSONArray("choices")?.optJSONObject(0)?.optJSONObject("delta")
                                if(delta!=null&&!delta.isNull("content"))append(delta.optString("content"))
                            } else if(!sse && !line.startsWith(":") && !line.startsWith("event:") && !line.startsWith("id:")){
                                raw.append(line)
                                if(raw.length>2000000)throw IllegalStateException()
                            }
                        }
                        if(!sse&&!request.cancelled)append(JSONObject(raw.toString()).getJSONArray("choices").getJSONObject(0).getJSONObject("message").getString("content"))
                    }
                }
                main.post {
                    if(task===request){
                        item.put("answer",text.toString())
                        if(text.isEmpty())finish(request,"failed","服务没有返回文字。") else finish(request,"done")
                    }
                }
            } catch (_: Exception) {
                main.post { finish(request,"failed","网络中断或服务响应无效，请检查 API 设置后重试。") }
            } finally {request.connection?.disconnect()}
        }
    }
}
