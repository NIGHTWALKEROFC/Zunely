package com.nw.zunely

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import java.security.MessageDigest

object Integrity {
    private const val PACKAGE = "com.nw.zunely"

    fun sealed(): Boolean = BuildConfig.CERT_PARTS.isNotEmpty()

    private fun expected(): String = BuildConfig.CERT_PARTS.reversed().joinToString("")

    private fun signatures(ctx: Context): List<ByteArray> {
        val pm = ctx.packageManager
        return if (Build.VERSION.SDK_INT >= 28) {
            val info = pm.getPackageInfo(ctx.packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            val signing = info.signingInfo ?: return emptyList()
            val list = if (signing.hasMultipleSigners()) signing.apkContentsSigners else signing.signingCertificateHistory
            list.map { it.toByteArray() }
        } else {
            @Suppress("DEPRECATION")
            val info = pm.getPackageInfo(ctx.packageName, PackageManager.GET_SIGNATURES)
            @Suppress("DEPRECATION")
            (info.signatures ?: emptyArray()).map { it.toByteArray() }
        }
    }

    fun ok(ctx: Context): Boolean {
        if (!sealed()) return true
        if (ctx.packageName != PACKAGE) return false
        return try {
            val want = expected().toByteArray()
            signatures(ctx).any { sig ->
                val hex = MessageDigest.getInstance("SHA-256").digest(sig).joinToString("") { "%02x".format(it) }
                MessageDigest.isEqual(hex.toByteArray(), want)
            }
        } catch (e: Exception) {
            false
        }
    }

    fun kill(): Nothing {
        Process.killProcess(Process.myPid())
        System.exit(10)
        throw IllegalStateException()
    }
}
