package dev.sudoku.offline

import android.graphics.drawable.AdaptiveIconDrawable
import android.graphics.drawable.VectorDrawable
import android.os.Build
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LauncherIconTest {
    @Test
    fun launcherUsesTheIconLayersSupportedByItsAndroidVersion() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val icon = context.getDrawable(context.applicationInfo.icon)
        if (Build.VERSION.SDK_INT < 26) {
            assertTrue(icon is VectorDrawable)
            return
        }

        assertTrue(icon is AdaptiveIconDrawable)
        if (Build.VERSION.SDK_INT >= 33) {
            assertNotNull((icon as AdaptiveIconDrawable).monochrome)
        }
    }
}
