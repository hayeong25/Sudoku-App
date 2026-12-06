package dev.sudoku.offline

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class SudokuScreenTest {
    @get:Rule
    val compose = createComposeRule()

    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    @Test
    fun editableCellAndNumberKeyExposeLocalizedActions() {
        val game = SudokuPuzzles.newGame()
        val cell = game.givens.indexOf(0)
        var selectedCell: Int? = null
        var enteredDigit: Int? = null

        compose.setContent {
            SudokuScreen(
                game = game,
                selectedCell = cell,
                noteMode = false,
                onSelect = { selectedCell = it },
                onDigit = { enteredDigit = it },
                onNoteMode = {},
                onErase = {},
                onUndo = {},
                onNewGame = {},
            )
        }

        val description = context.getString(
            R.string.cell_position,
            cell / 9 + 1,
            cell % 9 + 1,
            context.getString(R.string.cell_empty),
        )
        compose.onNodeWithContentDescription(description)
            .assertIsDisplayed()
            .assertIsSelected()
            .performClick()
        compose.onNode(hasText("1") and hasClickAction()).performScrollTo().performClick()
        compose.runOnIdle {
            assertEquals(cell, selectedCell)
            assertEquals(1, enteredDigit)
        }
    }

    @Test
    fun filledCellCanBeErasedButDoesNotAcceptNotes() {
        val initial = SudokuPuzzles.newGame()
        val cell = initial.givens.indexOf(0)
        val game = initial.input(cell, 1, false)

        compose.setContent {
            SudokuScreen(
                game = game,
                selectedCell = cell,
                noteMode = true,
                onSelect = {},
                onDigit = {},
                onNoteMode = {},
                onErase = {},
                onUndo = {},
                onNewGame = {},
            )
        }

        compose.onNodeWithText("1").assertIsNotEnabled()
        compose.onNodeWithText(context.getString(R.string.erase)).assertIsEnabled()
    }

    @OptIn(ExperimentalTestApi::class)
    @Test
    fun physicalKeyboardMovesAndEditsTheFocusedCell() {
        val initial = SudokuPuzzles.newGame()
        val game = mutableStateOf(initial)
        val selection = mutableStateOf<Int?>(null)
        compose.setContent {
            SudokuScreen(
                game = game.value,
                selectedCell = selection.value,
                noteMode = false,
                onSelect = { selection.value = it },
                onDigit = { digit -> game.value = game.value.input(checkNotNull(selection.value), digit, false) },
                onNoteMode = {},
                onErase = { game.value = game.value.erase(checkNotNull(selection.value)) },
                onUndo = {},
                onNewGame = {},
            )
        }

        val first = compose.onNodeWithContentDescription(cellDescription(initial, 0))
        first.performTouchInput { click() }
        first.assertIsFocused().performKeyInput {
            keyDown(Key.Four)
            keyUp(Key.Four)
            keyDown(Key.DirectionRight)
            keyUp(Key.DirectionRight)
        }
        val second = compose.onNodeWithContentDescription(cellDescription(initial, 1))
        second.assertIsSelected().assertIsFocused().performKeyInput {
            keyDown(Key.NumPad5)
            keyUp(Key.NumPad5)
        }
        compose.runOnIdle {
            assertEquals(4, game.value.values[0])
            assertEquals(5, game.value.values[1])
        }
        compose.onRoot().performKeyInput {
            keyDown(Key.Backspace)
            keyUp(Key.Backspace)
        }
        compose.runOnIdle { assertEquals(0, game.value.values[1]) }

        val given = initial.givens.indexOfFirst { it != 0 }
        compose.onNodeWithContentDescription(cellDescription(initial, given))
            .performTouchInput { click() }
            .performKeyInput {
                keyDown(Key.One)
                keyUp(Key.One)
            }
        compose.runOnIdle { assertEquals(initial.givens[given], game.value.values[given]) }
    }

    @Test
    fun narrowLargerTextLayoutPreservesBoardOrderAndCanReachActions() {
        val game = SudokuPuzzles.newGame()
        var noteClicks = 0

        compose.setContent {
            val density = LocalDensity.current
            CompositionLocalProvider(
                LocalLayoutDirection provides LayoutDirection.Rtl,
                LocalDensity provides Density(density.density, 2f),
            ) {
                Box(Modifier.size(272.dp, 440.dp)) {
                    SudokuScreen(
                        game = game,
                        selectedCell = game.givens.indexOf(0),
                        noteMode = false,
                        onSelect = {},
                        onDigit = {},
                        onNoteMode = { noteClicks++ },
                        onErase = {},
                        onUndo = {},
                        onNewGame = {},
                    )
                }
            }
        }

        val first = compose.onNodeWithContentDescription(cellDescription(game, 0)).fetchSemanticsNode()
        val second = compose.onNodeWithContentDescription(cellDescription(game, 1)).fetchSemanticsNode()
        assertTrue(first.boundsInRoot.left < second.boundsInRoot.left)
        compose.onNodeWithText(context.getString(R.string.notes))
            .performScrollTo()
            .assertIsDisplayed()
            .performClick()
        compose.runOnIdle { assertEquals(1, noteClicks) }
    }

    @Test
    fun smallBoardTapSelectsOnlyTheCellUnderThePointer() {
        val game = SudokuPuzzles.newGame()
        val selections = mutableListOf<Int>()

        compose.setContent {
            Box(Modifier.size(272.dp, 440.dp)) {
                SudokuScreen(
                    game = game,
                    selectedCell = null,
                    noteMode = false,
                    onSelect = { selections += it },
                    onDigit = {},
                    onNoteMode = {},
                    onErase = {},
                    onUndo = {},
                    onNewGame = {},
                )
            }
        }

        val first = compose.onNodeWithContentDescription(cellDescription(game, 0)).fetchSemanticsNode()
        val second = compose.onNodeWithContentDescription(cellDescription(game, 1)).fetchSemanticsNode()
        compose.onRoot().performTouchInput {
            click(Offset(first.boundsInRoot.left - 2f, first.boundsInRoot.center.y))
            click(Offset(first.boundsInRoot.right - 2f, first.boundsInRoot.center.y))
            click(Offset(second.boundsInRoot.left + 2f, second.boundsInRoot.center.y))
        }
        compose.runOnIdle { assertEquals(listOf(0, 1), selections) }
    }

    @Test
    fun compactPortraitShowsAllActionsWithoutScrolling() {
        val game = SudokuPuzzles.newGame()

        compose.setContent {
            Box(Modifier.size(360.dp, 600.dp)) {
                SudokuScreen(
                    game = game,
                    selectedCell = null,
                    noteMode = false,
                    onSelect = {},
                    onDigit = {},
                    onNoteMode = {},
                    onErase = {},
                    onUndo = {},
                    onNewGame = {},
                )
            }
        }

        for (action in listOf(R.string.notes, R.string.erase, R.string.undo)) {
            val label = context.getString(action)
            val node = compose.onNodeWithText(label).assertIsDisplayed().fetchSemanticsNode()
            assertEquals(label, node.size.height.toFloat(), node.boundsInRoot.height, 1f)
        }
    }

    @Test
    fun narrowWindowWithLargeTextStacksTheHeader() {
        val game = SudokuPuzzles.newGame()
        compose.setContent {
            val density = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(density.density, 2f)) {
                Box(Modifier.size(242.dp, 440.dp)) {
                    SudokuScreen(
                        game = game,
                        selectedCell = null,
                        noteMode = false,
                        onSelect = {},
                        onDigit = {},
                        onNoteMode = {},
                        onErase = {},
                        onUndo = {},
                        onNewGame = {},
                    )
                }
            }
        }

        val title = compose.onNodeWithText(context.getString(R.string.app_name))
            .assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val button = compose.onNodeWithText(context.getString(R.string.new_game))
            .assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        assertTrue(button.top >= title.bottom)
    }

    @Test
    fun startingOverWithUndoableChangesRequiresConfirmation() {
        val initial = SudokuPuzzles.newGame()
        val cell = initial.givens.indexOf(0)
        val game = initial.input(cell, 1, false).erase(cell)
        var restarts = 0

        compose.setContent {
            SudokuScreen(
                game = game,
                selectedCell = cell,
                noteMode = false,
                onSelect = {},
                onDigit = {},
                onNoteMode = {},
                onErase = {},
                onUndo = {},
                onNewGame = { restarts++ },
            )
        }

        compose.onNodeWithText(context.getString(R.string.new_game)).performClick()
        compose.onNodeWithText(context.getString(R.string.discard_progress)).assertIsDisplayed()
        compose.onNodeWithText(context.getString(R.string.cancel)).performClick()
        compose.runOnIdle { assertEquals(0, restarts) }
        compose.onNodeWithText(context.getString(R.string.new_game)).performClick()
        compose.onNodeWithText(context.getString(R.string.discard)).performClick()
        compose.runOnIdle { assertEquals(1, restarts) }
    }

    private fun cellDescription(game: SudokuGame, cell: Int): String {
        val description = if (game.givens[cell] == 0) {
            context.getString(R.string.cell_empty)
        } else {
            context.getString(R.string.cell_given, game.givens[cell])
        }
        return context.getString(R.string.cell_position, cell / 9 + 1, cell % 9 + 1, description)
    }
}
