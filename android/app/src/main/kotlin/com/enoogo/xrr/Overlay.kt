package com.enoogo.xrr

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import kotlin.math.abs

class Overlay : Service() {
    private val wm by lazy { getSystemService(WindowManager::class.java) }
    private val dp get() = resources.displayMetrics.density
    private fun px(n:Int)=(n*dp).toInt()
    private val mint = Color.rgb(132,235,207)
    private lateinit var panel: LinearLayout
    private lateinit var params: WindowManager.LayoutParams
    private lateinit var text: TextView
    private lateinit var editor: EditText
    private lateinit var pause: Button
    private lateinit var stop: Button
    private lateinit var scroll: ScrollView
    private lateinit var title: TextView
    private var compact=false
    private var draft=""
    private fun background()=GradientDrawable().apply {
        cornerRadius=px(if(compact)30 else 20).toFloat()
        setColor(Color.rgb(20,45,53))
    }
    private fun label(value:String,size:Float=15f)=TextView(this).apply {
        setTextColor(Color.WHITE);text=value;textSize=size
        gravity=Gravity.CENTER_VERTICAL
    }
    private fun button(value:String, action:()->Unit)=Button(this).apply {
        text=value;isAllCaps=false;setTextColor(mint);textSize=14f
        setPadding(0,0,0,0);setBackgroundColor(Color.TRANSPARENT)
        setOnClickListener { action() }
    }
    private fun LinearLayout.part(child:View,width:Int,height:Int,weight:Float=0f) {
        addView(child,LinearLayout.LayoutParams(width,height,weight))
    }

    override fun onBind(intent:Intent?):IBinder?=null

    override fun onCreate(){
        super.onCreate()
        Assistant.init(applicationContext)
        compact=Assistant.config.optBoolean("concealOverlay",false)
        val channel="xrr_reader"
        val intent=PendingIntent.getActivity(this,0,Intent(this,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
        val manager=getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(channel,"悬浮问答",NotificationManager.IMPORTANCE_LOW))
        val leave=PendingIntent.getService(this,1,Intent(this,Overlay::class.java).setAction("close"),PendingIntent.FLAG_IMMUTABLE)
        val pauseAction=PendingIntent.getService(this,2,Intent(this,Overlay::class.java).setAction("pause"),PendingIntent.FLAG_IMMUTABLE)
        val stopAction=PendingIntent.getService(this,3,Intent(this,Overlay::class.java).setAction("stop"),PendingIntent.FLAG_IMMUTABLE)
        val notification=Notification.Builder(this,channel).setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("AutoGLM XRR").setContentText("正在显示问答悬浮窗").setContentIntent(intent)
            .addAction(Notification.Action.Builder(null,"暂停/继续",pauseAction).build())
            .addAction(Notification.Action.Builder(null,"停止生成",stopAction).build())
            .addAction(Notification.Action.Builder(null,"关闭悬浮窗",leave).build()).setOngoing(true).build()
        try {
            if(Build.VERSION.SDK_INT>=34)startForeground(7,notification,ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            else startForeground(7,notification)
            params=WindowManager.LayoutParams(0,0,WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
                PixelFormat.TRANSLUCENT).apply {
                gravity=Gravity.TOP or Gravity.START
                softInputMode=WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
                x=px(12);y=px(84)
            }
            Assistant.overlayPosition()?.let { (x,y) -> params.x=x; params.y=y }
            panel=LinearLayout(this)
            build()
            wm.addView(panel,params)
            Assistant.notice=""
            Assistant.floating=true
            Assistant.overlayUpdate={ render() }
            Assistant.notifyViews()
        } catch (_:Exception) {
            Assistant.notice="悬浮窗无法启动，请检查系统授权和后台设置。"
            stopSelf()
        }
    }
    override fun onStartCommand(intent:Intent?, flags:Int,startId:Int):Int{
        when(intent?.action){
            "close" -> stopSelf()
            "pause" -> Assistant.pause()
            "stop" -> Assistant.stop()
        }
        return START_NOT_STICKY
    }
    private fun focus(value:Boolean){
        params.flags=if(value)params.flags and WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE.inv()
                     else params.flags or WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
        if(panel.isAttachedToWindow)wm.updateViewLayout(panel,params)
        if(!value && ::editor.isInitialized){
            getSystemService(InputMethodManager::class.java).hideSoftInputFromWindow(editor.windowToken,0)
            editor.clearFocus()
        }
    }
    private fun render(){
        if(compact)return
        val state=when {
            Assistant.paused -> "阅读暂停"
            Assistant.busy -> "生成中"
            Assistant.status=="stopped" -> "已停止"
            Assistant.status=="done" -> "已完成"
            else -> if(Assistant.config.optBoolean("demo")) "演示" else "问答"
        }
        title.text="XRR  ·  $state"
        text.text=Assistant.error.ifEmpty { Assistant.answer.ifEmpty { Assistant.question.ifEmpty { "拖动标题栏移动，点减号收起。" } } }
        pause.text=if(Assistant.paused)"继续阅读" else "暂停阅读"
        pause.isEnabled=Assistant.busy||Assistant.paused
        stop.isEnabled=Assistant.busy
        pause.alpha=if(pause.isEnabled)1f else .45f
        stop.alpha=if(stop.isEnabled)1f else .45f
        // fullScroll moves focus out of EditText while a reply streams.
        if(!Assistant.paused)scroll.post {
            scroll.scrollTo(0, maxOf(0, text.bottom - scroll.height))
        }
    }
    private fun bound(){
        val metrics=resources.displayMetrics
        params.x=params.x.coerceIn(0,maxOf(0,metrics.widthPixels-params.width))
        params.y=params.y.coerceIn(0,maxOf(0,metrics.heightPixels-params.height-px(48)))
    }
    private fun build(){
        if(::editor.isInitialized)draft=editor.text.toString()
        focus(false)
        panel.removeAllViews()
        panel.orientation=LinearLayout.VERTICAL
        panel.background=background()
        val metrics=resources.displayMetrics
        params.width=if(compact)px(56) else minOf(px(335),metrics.widthPixels-px(16))
        params.height=if(compact)px(56) else minOf(px(395),metrics.heightPixels-px(90))
        bound()
        if(compact){
            val ball=label("＋",23f).apply {gravity=Gravity.CENTER; setTextColor(mint);contentDescription="展开 XRR"}
            panel.part(ball,-1,-1);drag(ball)
        }else{
            val head=LinearLayout(this)
            title=label("",15f).apply {setPadding(px(16),0,0,0);setTextColor(mint)}
            head.part(title,0,-1,1f);drag(title)
            head.part(button("−"){compact=true;build()},px(46),-1)
            head.part(button("×"){stopSelf()},px(46),-1)
            panel.part(head,-1,px(48))
            scroll=ScrollView(this)
text=label("",Assistant.config.optInt("appFont",17).toFloat()).apply { setPadding(px(16),px(4),px(16),px(8));setTextIsSelectable(true) }
            scroll.addView(text);panel.part(scroll,-1,0,1f)
            val actions=LinearLayout(this)
            pause=button("暂停阅读"){Assistant.pause()}
            stop=button("停止生成"){Assistant.stop()}
            actions.part(pause,0,-1,1f);actions.part(stop,0,-1,1f)
            actions.part(button("新对话"){Assistant.reset();editor.text.clear()},0,-1,1f)
            panel.part(actions,-1,px(42))
            val bottom=LinearLayout(this)
            editor=EditText(this).apply {
                setText(draft);hint="输入问题";textSize=15f;setTextColor(Color.WHITE);setHintTextColor(Color.LTGRAY)
                maxLines=3;minLines=1;setPadding(px(16),0,px(5),px(4))
                setOnTouchListener { _,event ->
                    if(event.action==MotionEvent.ACTION_DOWN){
                        focus(true)
                        postDelayed({requestFocus();getSystemService(InputMethodManager::class.java).showSoftInput(this,0)},130)
                    }
                    false
                }
            }
            bottom.part(editor,0,-1,1f)
            bottom.part(button("发送"){
                val q=editor.text.toString().trim()
                if(q.isEmpty()||q.length>16000){editor.error="请输入 1 到 16000 字的问题";return@button}
                focus(false);editor.text.clear();Assistant.send(q,Assistant.busy)
            },px(68),-1)
            panel.part(bottom,-1,px(60))
            render()
        }
        if(panel.isAttachedToWindow)wm.updateViewLayout(panel,params)
    }
    private fun drag(handle: View) {
        var dx=0f;var dy=0f;var sx=0;var sy=0;var moved=false
        handle.setOnClickListener { if(compact){compact=false;build()} else focus(false) }
        handle.setOnTouchListener { view,event ->
            when(event.action) {
                MotionEvent.ACTION_DOWN -> { sx=params.x;sy=params.y;dx=event.rawX;dy=event.rawY;moved=false }
                MotionEvent.ACTION_MOVE -> {
                    if(abs(event.rawX-dx)+abs(event.rawY-dy)>px(5))moved=true
                    if(moved){
                        params.x=sx+(event.rawX-dx).toInt();params.y=sy+(event.rawY-dy).toInt()
                        bound();Assistant.saveOverlayPosition(params.x,params.y);wm.updateViewLayout(panel,params)
                    }
                }
                MotionEvent.ACTION_UP -> if(!moved)view.performClick()
            }
            true
        }
    }
    override fun onConfigurationChanged(newConfig:android.content.res.Configuration){
        super.onConfigurationChanged(newConfig)
        if(::panel.isInitialized && panel.isAttachedToWindow)build()
    }
    override fun onDestroy(){
        Assistant.overlayUpdate=null
        Assistant.floating=false
        if(::panel.isInitialized && panel.isAttachedToWindow)wm.removeViewImmediate(panel)
        Assistant.notifyViews()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }
}
