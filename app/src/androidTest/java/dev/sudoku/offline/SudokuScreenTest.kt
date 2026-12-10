package dev.sudoku.offline

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.PixelMap
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.captureToImage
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
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.test.filters.SdkSuppress
import androidx.test.platform.app.InstrumentationRegistry
import kotlin.math.roundToInt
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
        compose.onNodeWithContentDescription(context.getString(R.string.notes)).assertIsSelected()
        compose.onNodeWithContentDescription(context.getString(R.string.erase)).assertIsEnabled()
        compose.onNodeWithContentDescription(context.getString(R.string.undo)).assertIsEnabled()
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

    @OptIn(ExperimentalTestApi::class)
    @Test
    fun tabSelectionAndKeyboardFocusFollowTheSameCellAcrossWindowWidths() {
        val initial = SudokuPuzzles.newGame()
        val game = mutableStateOf(initial)
        val selection = mutableStateOf<Int?>(null)
        val width = mutableStateOf(640.dp)
        compose.setContent {
            val density = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(density.density / 2, density.fontScale)) {
                Box(Modifier.width(width.value)) {
                    SudokuScreen(
                        game = game.value,
                        selectedCell = selection.value,
                        noteMode = false,
                        onSelect = { selection.value = it },
                        onDigit = { digit -> game.value = game.value.input(checkNotNull(selection.value), digit, false) },
                        onNoteMode = {},
                        onErase = {},
                        onUndo = {},
                        onNewGame = {},
                    )
                }
            }
        }

        val first = compose.onNodeWithContentDescription(cellDescription(initial, 0))
        first.performClick().assertIsFocused().performKeyInput {
            keyDown(Key.Tab)
            keyUp(Key.Tab)
        }
        val second = compose.onNodeWithContentDescription(cellDescription(initial, 1))
        second.assertIsFocused().assertIsSelected()
        compose.runOnIdle { width.value = 360.dp }
        second.assertIsFocused().assertIsSelected().performKeyInput {
            keyDown(Key.Five)
            keyUp(Key.Five)
        }
        compose.runOnIdle {
            assertEquals(0, game.value.values[0])
            assertEquals(5, game.value.values[1])
        }
    }

    @Test
    fun tappingTheFocusedPositionAfterStartingNewPuzzleSelectsItAgain() {
        val initial = SudokuPuzzles.newGame()
        val next = SudokuPuzzles.newGame(SudokuPuzzles.nextId(SudokuDifficulty.EASY, initial.puzzleId))
        val cell = initial.givens.indices.first { initial.givens[it] == 0 && next.givens[it] == 0 }
        val game = mutableStateOf(initial)
        val selection = mutableStateOf<Int?>(null)
        compose.setContent {
            SudokuScreen(
                game = game.value,
                selectedCell = selection.value,
                noteMode = false,
                onSelect = { selection.value = it },
                onDigit = {},
                onNoteMode = {},
                onErase = {},
                onUndo = {},
                onNewGame = {},
            )
        }

        val position = compose.onNodeWithContentDescription(cellDescription(initial, cell))
        position.performTouchInput { click() }.assertIsFocused().assertIsSelected()

        compose.runOnIdle {
            game.value = next
            selection.value = null
        }
        position.assertIsFocused().assert(SemanticsMatcher.expectValue(SemanticsProperties.Selected, false))
        position.performTouchInput { click() }.assertIsSelected()
        compose.onNode(hasText("1") and hasClickAction()).assertIsEnabled()
    }

    @Test
    fun viewportAvoidsSeparatingAndOccludingWindowFeatures() {
        val content = IntRect(14, 24, 706, 820)
        assertEquals(IntRect(14, 24, 350, 820), sudokuPane(content, IntRect(350, 0, 370, 844)))
        assertEquals(IntRect(14, 420, 706, 820), sudokuPane(content, IntRect(0, 420, 720, 420)))
        assertEquals(IntRect(260, 24, 706, 820), sudokuPane(content, IntRect(250, 0, 260, 844)))
        assertEquals(content, sudokuPane(content, IntRect(0, 0, 8, 844)))
        assertEquals(content, sudokuPane(content, null))
    }

    @Test
    fun foldedViewportKeepsBoardAndLargeTextPrivacyControlInTheSamePane() {
        val game = SudokuPuzzles.newGame()
        val hinge = mutableStateOf<IntRect?>(null)
        var hingeRightInRoot = 0f
        var privacyOpened = false
        compose.setContent {
            val density = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(density.density, 2f)) {
                Box(Modifier.size(360.dp, 600.dp).onGloballyPositioned { coordinates ->
                    val start = coordinates.positionInWindow()
                    val seam = coordinates.size.width / 3
                    hingeRightInRoot = coordinates.positionInRoot().x + seam + 8
                    hinge.value = IntRect(
                        start.x.roundToInt() + seam,
                        start.y.roundToInt(),
                        start.x.roundToInt() + seam + 8,
                        start.y.roundToInt() + coordinates.size.height,
                    )
                }) {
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
                        separatingHinge = hinge.value,
                        onShowPrivacy = { privacyOpened = true },
                    )
                }
            }
        }

        val firstCell = compose.onNodeWithContentDescription(cellDescription(game, 0))
            .performScrollTo().assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        assertTrue(firstCell.left + 1 >= hingeRightInRoot)
        val privacy = compose.onNodeWithText(context.getString(R.string.privacy_title))
            .performScrollTo().assertIsDisplayed().performClick().fetchSemanticsNode().boundsInRoot
        assertTrue(privacy.left + 1 >= hingeRightInRoot)
        compose.runOnIdle { assertTrue(privacyOpened) }
    }

    @Test
    fun selectedCandidatesAreReadableApartFromTheSmallBoard() {
        val initial = SudokuPuzzles.newGame()
        val cell = initial.givens.indexOf(0)
        val game = initial.input(cell, 1, true).input(cell, 4, true).input(cell, 9, true)
        compose.setContent {
            val density = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(density.density, 2f)) {
                Box(Modifier.size(242.dp, 440.dp)) {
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
            }
        }

        compose.onNodeWithText(context.getString(R.string.cell_notes, "1, 4, 9")).assertIsDisplayed()
    }

    @Test
    fun recoveredUndoHistoryWarningIsVisibleAndAnnounced() {
        compose.setContent {
            SudokuScreen(
                game = SudokuPuzzles.newGame().copy(historyWasDamaged = true),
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

        compose.onNodeWithText(context.getString(R.string.undo_history_recovered))
            .assertIsDisplayed()
            .assert(SemanticsMatcher.expectValue(SemanticsProperties.LiveRegion, LiveRegionMode.Polite))
    }

    @SdkSuppress(minSdkVersion = 26)
    @Test
    fun conflictingDigitsHaveAVisibleMarkerIndependentOfHue() {
        val initial = SudokuPuzzles.newGame()
        val given = (0..8).first { initial.givens[it] != 0 }
        val empty = (0..8).first { initial.givens[it] == 0 }
        val game = initial.input(empty, initial.givens[given], false)
        val ordinary = (0..8).first { game.values[it] != 0 && it !in game.conflicts }
        compose.setContent {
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

        fun cellPixels(cell: Int): PixelMap = compose.onNodeWithContentDescription(cellDescription(game, cell))
            .captureToImage().toPixelMap()

        fun hasMarker(pixels: PixelMap): Boolean {
            val row = (pixels.height * 0.84f).toInt()
            val background = pixels[pixels.width / 8, row].luminance()
            return (pixels.width * 2 / 5..pixels.width * 3 / 5).all { column ->
                val mark = pixels[column, row].luminance()
                (maxOf(mark, background) + 0.05f) / (minOf(mark, background) + 0.05f) >= 3f
            }
        }

        assertTrue("Entered duplicate has no visible marker", hasMarker(cellPixels(empty)))
        assertTrue("Fixed duplicate has no visible marker", hasMarker(cellPixels(given)))
        assertTrue("A non-conflicting cell has a conflict marker", !hasMarker(cellPixels(ordinary)))
    }

    @Test
    fun gridLinesContrastWithEveryCellBackgroundInBothPalettes() {
        for (dark in listOf(false, true)) {
            val colors = sudokuColors(dark)
            val line = sudokuGridColor(colors).luminance()
            for (background in listOf(colors.surface, colors.primaryContainer, colors.surfaceVariant, colors.errorContainer)) {
                val fill = background.luminance()
                assertTrue("dark=$dark background=$background", (maxOf(line, fill) + 0.05f) / (minOf(line, fill) + 0.05f) >= 3f)
            }
        }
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
        compose.onNodeWithContentDescription(context.getString(R.string.notes))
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
            compose.onNodeWithText(label).assertDoesNotExist()
            val node = compose.onNodeWithContentDescription(label).assertIsDisplayed().fetchSemanticsNode()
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
                        onShowPrivacy = {},
                    )
                }
            }
        }

        compose.onNodeWithText(context.getString(R.string.app_name)).assertDoesNotExist()
        val remaining = game.values.count { it == 0 }
        compose.onNodeWithText("$remaining cells left").assertDoesNotExist()
        compose.onNodeWithText("빈칸 ${remaining}개").assertDoesNotExist()
        val button = compose.onNodeWithText(context.getString(R.string.new_game))
            .assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val privacy = compose.onNodeWithText(context.getString(R.string.privacy_title))
            .assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        assertTrue(privacy.top >= button.bottom)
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
        val description = when {
            game.givens[cell] != 0 -> context.getString(R.string.cell_given, game.givens[cell])
            game.values[cell] != 0 -> context.getString(R.string.cell_entered, game.values[cell])
            else -> context.getString(R.string.cell_empty)
        }
        return context.getString(R.string.cell_position, cell / 9 + 1, cell % 9 + 1, description)
    }
}
