package com.maproxy.app

import android.content.Context

/**
 * Engine-independent operations the Flutter plugin needs from the in-process core.
 *
 * A second core implements this interface (or provides its own Android engine
 * plugin); MaProxyPlugin itself contains no Hiddify imports.
 */
interface MaCoreHost {
    /** Starts the core; [onStopped] receives Hiddify-style message type + text. */
    fun setup(
        context: Context,
        baseDir: String,
        workingDir: String,
        tempDir: String,
        grpcPort: Int,
        debug: Boolean,
        appVersion: String,
        onStopped: (Int, String?) -> Unit,
    )

    /** Stops gRPC/core and releases the platform bridge. */
    fun close()

    /** Best-effort emergency stop used by the background/always-on watchdog. */
    fun forceClose()

    /** Doze: close idle sockets and pause background timers in the core. */
    fun pause()

    /** Doze ended: resume the core and let it refresh stale connections. */
    fun wake()

    fun serverPublicKey(): ByteArray?
    fun version(): String
    fun selfTest(): Boolean
}

/**
 * The single Android-side selection point for the core implementation.
 * Keep Hiddify-specific code in HiddifyCoreHost.
 */
object MaCoreRuntime {
    val host: MaCoreHost = HiddifyCoreHost
}
