package dev.sudoku.offline

import android.content.res.Configuration
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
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
import org.junit.Assume.assumeTrue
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
    fun unfinishedGameCanBeContinuedAndCompletedGameOffersNewDifficulties() {
        requireDisposableDevice()
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val store = LocalGameStore(context)
        val original = runBlocking { store.load() }
        val puzzle = SudokuPuzzles.newGame("puzzle-001")
        val solution = "451876932678293154923514786395741268216385479847962513162437895539128647784659321"
        val lastCell = puzzle.givens.indexOf(0)
        val game = puzzle.givens.indices.filter { it != lastCell && puzzle.givens[it] == 0 }
            .fold(puzzle) { current, cell -> current.input(cell, solution[cell] - '0', noteMode = false) }
        val cellLabel = context.getString(
            R.string.cell_position,
            lastCell / 9 + 1,
            lastCell % 9 + 1,
            context.getString(R.string.cell_empty),
        )
        val completion = context.getString(R.string.puzzle_complete)
        val easy = context.getString(R.string.difficulty_easy)

        try {
            runBlocking { store.save(game) }
            ActivityScenario.launch(MainActivity::class.java).use {
                waitForAction(easy)
                compose.onNodeWithContentDescription(cellLabel).assertDoesNotExist()
                compose.onNodeWithText("Continue").performClick()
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
                waitForAction(easy)
                compose.onNodeWithText("Continue").assertDoesNotExist()
                compose.onNodeWithText(completion).assertDoesNotExist()
            }
        } finally {
            runBlocking { store.save(original) }
        }
    }

    @Test
    fun openSourceNoticesAreAvailableFromPrivacy() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val privacy = context.getString(R.string.privacy_title)
        val licenses = context.getString(R.string.open_source_licenses)
        val close = context.getString(R.string.close)

        ActivityScenario.launch(MainActivity::class.java).use {
            waitForAction(privacy)
            compose.onNodeWithText(privacy).performClick()
            compose.onNodeWithText(licenses).performClick()
            compose.onNodeWithText(licenses).assertIsDisplayed()
            compose.onNodeWithText("Protocol Buffers", substring = true).assertIsDisplayed()
            compose.onNodeWithText(close).performClick()
            compose.onNodeWithText(context.getString(R.string.privacy_details)).assertIsDisplayed()
        }
    }

    @Test
    fun choosingDifficultyRespectsDiscardAndPersistsTheNewPuzzle() {
        requireDisposableDevice()
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val store = LocalGameStore(context)
        val original = runBlocking { store.load() }
        val puzzle = SudokuPuzzles.newGame()
        val edited = puzzle.input(puzzle.givens.indexOf(0), 5, noteMode = false)
        val newGame = context.getString(R.string.new_game)
        val hard = context.getString(R.string.difficulty_hard)
        val discard = context.getString(R.string.discard)
        val cancel = context.getString(R.string.cancel)
        val privacy = context.getString(R.string.privacy_title)
        val privacyDetails = context.getString(R.string.privacy_details)

        try {
            runBlocking { store.save(edited) }
            ActivityScenario.launch(MainActivity::class.java).use {
                waitForAction(hard)
                compose.onNodeWithText("Continue").assertIsDisplayed()
                compose.onNodeWithText(privacy).performClick()
                compose.onNodeWithText(privacyDetails).assertIsDisplayed()
                compose.onNodeWithText(context.getString(R.string.close)).performClick()
                compose.onNodeWithText(privacyDetails).assertIsNotDisplayed()

                compose.onNodeWithText(hard).performClick()
                compose.onNodeWithText(cancel).performClick()
                assertEquals(edited, runBlocking { store.load() })

                compose.onNodeWithText(hard).assertIsDisplayed().performClick()
                compose.onNodeWithText(discard).performClick()
                compose.waitUntil(5_000) { runBlocking { store.load().puzzleId.startsWith("hard-") } }
                waitForAction(newGame)
                val otherDifficulties = listOf(
                    R.string.difficulty_easy to "easy-",
                    R.string.difficulty_medium to "medium-",
                )
                for ((label, prefix) in otherDifficulties) {
                    waitForAction(newGame)
                    compose.onNodeWithText(newGame).performClick()
                    compose.onNodeWithText(context.getString(label)).performClick()
                    compose.waitUntil(5_000) { runBlocking { store.load().puzzleId.startsWith(prefix) } }
                }
            }
            val stored = runBlocking { store.load() }
            assertEquals(SudokuPuzzles.newGame(stored.puzzleId), stored)
        } finally {
            runBlocking { store.save(original) }
        }
    }

    private fun waitForAction(label: String) {
        compose.waitUntil(5_000) {
            compose.onAllNodes(hasText(label) and hasClickAction()).fetchSemanticsNodes().isNotEmpty()
        }
    }

    private fun requireDisposableDevice() {
        val arguments = InstrumentationRegistry.getArguments()
        assumeTrue(
            "Set disposableDevice=true on an isolated test device before replacing app progress",
            arguments.getString("disposableDevice") == "true",
        )
    }
}
