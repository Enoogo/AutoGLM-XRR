package com.enoogo.xrr

import android.content.Intent
import android.provider.Settings
import android.service.quicksettings.TileService
import android.service.quicksettings.Tile
import android.net.Uri
import android.os.Build

class OverlayTile : TileService() {
    override fun onClick() {
        super.onClick()
        Assistant.init(applicationContext)
        if (!Settings.canDrawOverlays(this)) {
            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
            startActivityAndCollapse(intent)
            return
        }
        val intent = Intent(this, Overlay::class.java)
        if (Assistant.floating) stopService(intent)
        else if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent) else startService(intent)
        qsTile?.apply {
            state = if (!Assistant.floating) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
            updateTile()
        }
    }
}
