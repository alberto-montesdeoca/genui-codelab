package com.verygoodventures.genui.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class AppSmokeTest {
    @Test
    fun developmentFlavorTargetsTheEmulatorHost() {
        assertEquals("http://10.0.2.2:8080", BuildConfig.API_BASE_URL)
        assertTrue(BuildConfig.ALLOW_INSECURE)
    }

    @Test
    fun hiltApplicationStarts() {
        val application = RuntimeEnvironment.getApplication()
        assertTrue(application is GenUiApplication)
        assertEquals("com.verygoodventures.genui_codelab.dev", application.packageName)
    }
}
