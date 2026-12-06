package dev.sudoku.offline

import android.content.res.Configuration
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isEnabled
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertTrue
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class PlayFlowTest {
    @get:Rule
    val compose = createEmptyComposeRule()

    @Test
    fun launchWindowBackgroundMatchesDayAndNight() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        for ((nightMode, expectedColor) in listOf(
            Configuration.UI_MODE_NIGHT_NO to 0xFFF7F6F0.toInt(),
            Configuration.UI_MODE_NIGHT_YES to 0xFF111520.toInt(),
        )) {
            val config = Configuration(context.resources.configuration)
            config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or nightMode
            val themedContext = context.createConfigurationContext(config)
            val theme = themedContext.resources.newTheme().apply {
                applyStyle(context.applicationInfo.theme, true)
            }
            val attributes = theme.obtainStyledAttributes(intArrayOf(android.R.attr.windowBackground))
            try {
                assertEquals(expectedColor, attributes.getColor(0, 0))
            } finally {
                attributes.recycle()
            }
        }
    }

    @Test
    fun openedGameCanBeFinishedAndReopenedFromLocalStorage() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val store = LocalGameStore(context)
        val original = runBlocking { store.load() }
        val puzzle = SudokuPuzzles.newGame("puzzle-001")
        val solution = "451876932678293154923514786395741268216385479847962513162437895539128647784659321"
        val lastCell = puzzle.givens.indexOf(0)
        val game = puzzle.copy(
            values = solution.mapIndexed { cell, value -> if (cell == lastCell) 0 else value - '0' },
        )
        val cellLabel = context.getString(
            R.string.cell_position,
            lastCell / 9 + 1,
            lastCell % 9 + 1,
            context.getString(R.string.cell_empty),
        )
        val completion = context.getString(R.string.puzzle_complete)

        try {
            runBlocking { store.save(game) }
            ActivityScenario.launch(MainActivity::class.java).use {
                compose.waitUntil(5_000) {
                    compose.onAllNodes(hasContentDescription(cellLabel))
                        .fetchSemanticsNodes().isNotEmpty()
                }
                compose.onNodeWithContentDescription(cellLabel).performClick()
                val key = hasText(solution[lastCell].toString()) and hasClickAction() and isEnabled()
                compose.waitUntil(5_000) { compose.onAllNodes(key).fetchSemanticsNodes().isNotEmpty() }
                compose.onNode(key).performScrollTo().performClick()
                compose.waitUntil(5_000) {
                    compose.onAllNodes(hasText(completion)).fetchSemanticsNodes().isNotEmpty()
                }
                compose.onNodeWithText(completion).assertIsDisplayed()
            }
            assertTrue(runBlocking { store.load().isComplete })
            ActivityScenario.launch(MainActivity::class.java).use {
                compose.waitUntil(5_000) {
                    compose.onAllNodes(hasText(completion)).fetchSemanticsNodes().isNotEmpty()
                }
                compose.onNodeWithText(completion).assertIsDisplayed()
            }
        } finally {
            runBlocking { store.save(original) }
        }
    }
}
