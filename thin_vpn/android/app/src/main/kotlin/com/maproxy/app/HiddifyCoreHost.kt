package com.maproxy.app

import android.content.Context
import android.util.Log
import com.hiddify.core.CoreStoppedListener
import com.hiddify.core.SetupOptions
import com.hiddify.core.clearCoreStoppedListener
import com.hiddify.core.close
import com.hiddify.core.getServerPublicKey
import com.hiddify.core.pause as corePause
import com.hiddify.core.redirectStderr
import com.hiddify.core.setCoreStoppedListener
import com.hiddify.core.setupWithPlatform
import com.hiddify.core.wake as coreWake
import java.io.File

/** Hiddify-core 6.2.1 implementation of the Android [MaCoreHost]. */
object HiddifyCoreHost : MaCoreHost {
    private const val TAG = "HiddifyCoreHost"
    private const val FG_MODE = 3 // SetupMode_GRPC_NORMAL_INSECURE

    override fun setup(
        context: Context,
        baseDir: String,
        workingDir: String,
        tempDir: String,
        grpcPort: Int,
        debug: Boolean,
        appVersion: String,
        onStopped: (Int, String?) -> Unit,
    ) {
        MaPlatform.init(context)
        setupWithPlatform(
            SetupOptions(
                baseDir,
                workingDir,
                tempDir,
                "127.0.0.1:$grpcPort",
                "",
                debug,
                FG_MODE,
                false,
                0L,
                false,
                appVersion,
                appVersion,
            ),
            MaPlatform,
        )
        // Redirect the Go runtime's own stderr (panics) to a file next to the core logs.
        runCatching { redirectStderr(File(workingDir, "stderr-app.log").path) }
        setCoreStoppedListener(CoreStoppedListener { messageType, message ->
            onStopped(messageType, message)
        })
    }

    override fun close() {
        runCatching { clearCoreStoppedListener() }
        MaPlatform.release()
        runCatching { close(FG_MODE) }
            .onFailure { Log.w(TAG, "HiddifyCore.close failed", it) }
    }

    override fun forceClose() {
        runCatching { MaPlatform.release() }
        runCatching { close(FG_MODE) }
    }

    override fun pause() {
        runCatching { corePause() }.onFailure { Log.w(TAG, "HiddifyCore.pause failed", it) }
    }

    override fun wake() {
        runCatching { coreWake() }.onFailure { Log.w(TAG, "HiddifyCore.wake failed", it) }
    }

    override fun serverPublicKey(): ByteArray? = getServerPublicKey()
    override fun version(): String = "6.2.1"
    override fun selfTest(): Boolean = true
}
