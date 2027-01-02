package com.maproxy.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * App-level auto-start without Android Always-on VPN: after a reboot or after
 * the app itself is updated, bring the VPN back if the user was connected.
 * [MaVpnService] then starts the headless Flutter session, which connects
 * with the saved profiles; an explicit in-app Disconnect clears the flag.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return
        val prefs = context.getSharedPreferences("maproxy_flags", Context.MODE_PRIVATE)
        if (!prefs.getBoolean("desired_connected", false)) {
            Log.i(TAG, "auto-start skipped: user was not connected ($action)")
            return
        }
        if (MaVpnService.isRunning()) return
        try {
            val service = Intent(context, MaVpnService::class.java)
                .setAction(MaVpnService.ACTION_AUTO_START)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(service)
            } else {
                context.startService(service)
            }
            Log.i(TAG, "auto-start requested after $action")
        } catch (e: Exception) {
            Log.w(TAG, "auto-start failed after $action", e)
        }
    }

    companion object {
        private const val TAG = "MaBootReceiver"
    }
}
