package com.nw.zunely

import android.app.Application

class ZunelyApp : Application() {
    override fun onCreate() {
        super.onCreate()
        if (!Integrity.ok(this)) Integrity.kill()
    }
}
