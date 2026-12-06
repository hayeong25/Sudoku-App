package dev.sudoku.offline

import android.view.KeyEvent as AndroidKeyEvent
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEvent
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isAltPressed
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.isMetaPressed
import androidx.compose.ui.input.key.isShiftPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalViewConfiguration
import androidx.compose.ui.platform.ViewConfiguration
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

private const val BoardSide = 9
private const val BoxSide = 3
private val screenGap = 14.dp
private val controlGap = 7.dp
private val minimumControlHeight = 48.dp

private val LightColors = lightColorScheme(
    primary = Color(0xFF3B4E87),
    onPrimary = Color.White,
    primaryContainer = Color(0xFFDCE3FC),
    onPrimaryContainer = Color(0xFF192C5F),
    secondaryContainer = Color(0xFFE7EBF9),
    onSecondaryContainer = Color(0xFF293653),
    surface = Color(0xFFFFFEFB),
    onSurface = Color(0xFF202539),
    surfaceVariant = Color(0xFFEBEDF6),
    onSurfaceVariant = Color(0xFF464E64),
    background = Color(0xFFF7F6F0),
    onBackground = Color(0xFF202539),
    outline = Color(0xFF676F86),
    outlineVariant = Color(0xFFABB2C5),
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFFB9C8FF),
    onPrimary = Color(0xFF1B2A53),
    primaryContainer = Color(0xFF354778),
    onPrimaryContainer = Color(0xFFE4EBFF),
    secondaryContainer = Color(0xFF323E5B),
    onSecondaryContainer = Color(0xFFE4EBFF),
    surface = Color(0xFF1A1E2A),
    onSurface = Color(0xFFE9EAF3),
    surfaceVariant = Color(0xFF272F43),
    onSurfaceVariant = Color(0xFFC5C9D9),
    background = Color(0xFF111520),
    onBackground = Color(0xFFE9EAF3),
    outline = Color(0xFFA6AFC6),
    outlineVariant = Color(0xFF5B647B),
)

@Composable
fun SudokuScreen(
    game: SudokuGame,
    selectedCell: Int?,
    noteMode: Boolean,
    onSelect: (Int) -> Unit,
    onDigit: (Int) -> Unit,
    onNoteMode: () -> Unit,
    onErase: () -> Unit,
    onUndo: () -> Unit,
    onNewGame: () -> Unit,
    modifier: Modifier = Modifier,
) {
    var confirmNewGame by rememberSaveable { mutableStateOf(false) }
    val conflicts = game.conflicts
    val remaining = game.values.count { it == 0 }
    val colors = if (isSystemInDarkTheme()) DarkColors else LightColors
    val selected = selectedCell?.takeIf { it in game.values.indices }
    val canEdit = selected != null && game.givens[selected] == 0 && !game.isComplete
    val canEnterDigit = selected != null && canEdit && (!noteMode || game.values[selected] == 0)
    val canErase = selected != null && canEdit &&
        (game.values[selected] != 0 || game.notes[selected] != 0)
    val startNewGame = {
        val hasProgress = game.history.isNotEmpty() ||
            game.values != game.givens || game.notes.any { it != 0 }
        if (!game.isComplete && hasProgress) {
            confirmNewGame = true
        } else {
            onNewGame()
        }
    }

    MaterialTheme(colorScheme = colors) {
        Surface(modifier.fillMaxSize(), color = colors.background) {
            BoxWithConstraints(
                Modifier.fillMaxSize()
                    .windowInsetsPadding(WindowInsets.safeDrawing)
                    .padding(horizontal = 14.dp, vertical = 12.dp),
            ) {
                val wide = maxWidth >= 560.dp
                val contentWidth = minOf(maxWidth, if (wide) 812.dp else 464.dp)
                val stackHeader = contentWidth < 220.dp ||
                    (contentWidth < 280.dp && LocalDensity.current.fontScale > 1.3f)
                val keypadColumns = if (wide || contentWidth < 264.dp) 3 else 5
                val keypadRows = (BoardSide + keypadColumns - 1) / keypadColumns
                val boardWidth = if (wide) {
                    minOf(contentWidth - 238.dp, 464.dp, maxOf(204.dp, maxHeight - 92.dp))
                } else {
                    val controlsHeight = minimumControlHeight * (keypadRows + 1) + controlGap * keypadRows
                    val headerHeight = if (stackHeader) 176.dp else 64.dp
                    val boardHeight = maxHeight - headerHeight - screenGap * 2 - controlsHeight
                    minOf(contentWidth, maxOf(216.dp, boardHeight))
                }
                Column(
                    Modifier.fillMaxSize().verticalScroll(rememberScrollState()),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(screenGap),
                ) {
                    PuzzleHeader(
                        remaining = remaining,
                        complete = game.isComplete,
                        hasConflicts = conflicts.isNotEmpty(),
                        onNewGame = startNewGame,
                        stacked = stackHeader,
                        modifier = Modifier.width(contentWidth),
                    )
                    if (wide) {
                        Row(
                            modifier = Modifier.width(contentWidth),
                            horizontalArrangement = Arrangement.spacedBy(18.dp, Alignment.CenterHorizontally),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            SudokuBoard(game, selected, conflicts, onSelect, onDigit, onErase, boardWidth)
                            PuzzleControls(
                                noteMode, canEnterDigit, canErase, game.history.isNotEmpty(), keypadColumns,
                                onDigit, onNoteMode, onErase, onUndo,
                                modifier = Modifier.widthIn(max = 280.dp).weight(1f, fill = false),
                            )
                        }
                    } else {
                        SudokuBoard(game, selected, conflicts, onSelect, onDigit, onErase, boardWidth)
                        PuzzleControls(
                            noteMode, canEnterDigit, canErase, game.history.isNotEmpty(),
                            keypadColumns,
                            onDigit, onNoteMode, onErase, onUndo,
                            modifier = Modifier.width(contentWidth),
                        )
                    }
                }
            }
        }

        if (confirmNewGame) {
            AlertDialog(
                onDismissRequest = { confirmNewGame = false },
                title = { Text(stringResource(R.string.discard_progress)) },
                text = { Text(stringResource(R.string.discard_message)) },
                dismissButton = {
                    TextButton(onClick = { confirmNewGame = false }) {
                        Text(stringResource(R.string.cancel))
                    }
                },
                confirmButton = {
                    Button(onClick = {
                        confirmNewGame = false
                        onNewGame()
                    }) {
                        Text(stringResource(R.string.discard))
                    }
                },
            )
        }
    }
}

@Composable
private fun PuzzleHeader(
    remaining: Int,
    complete: Boolean,
    hasConflicts: Boolean,
    onNewGame: () -> Unit,
    stacked: Boolean,
    modifier: Modifier = Modifier,
) {
    val colors = MaterialTheme.colorScheme
    val status = when {
        complete -> stringResource(R.string.puzzle_complete)
        hasConflicts -> stringResource(R.string.puzzle_has_conflicts)
        else -> pluralStringResource(R.plurals.cells_remaining, remaining, remaining)
    }
    val title: @Composable (Modifier) -> Unit = { titleModifier ->
        Column(titleModifier, verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                stringResource(R.string.app_name),
                modifier = Modifier.semantics { heading() },
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.Bold,
            )
            Text(
                status,
                modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                color = if (hasConflicts) colors.error else colors.onSurfaceVariant,
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
    val action: @Composable () -> Unit = {
        val buttonWidth = if (stacked) Modifier else Modifier.widthIn(max = 148.dp)
        OutlinedButton(
            onClick = onNewGame,
            modifier = buttonWidth.heightIn(min = minimumControlHeight),
            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 8.dp),
        ) {
            Text(stringResource(R.string.new_game), textAlign = TextAlign.Center)
        }
    }
    if (stacked) {
        Column(modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            title(Modifier)
            action()
        }
    } else {
        Row(
            modifier,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            title(Modifier.weight(1f))
            action()
        }
    }
}

@Composable
private fun SudokuBoard(
    game: SudokuGame,
    selection: Int?,
    conflicts: Set<Int>,
    onSelect: (Int) -> Unit,
    onDigit: (Int) -> Unit,
    onErase: () -> Unit,
    width: Dp,
) {
    val colors = MaterialTheme.colorScheme
    val cellFocus = remember { List(BoardSide * BoardSide) { FocusRequester() } }
    val complete = game.isComplete
    val configuration = LocalViewConfiguration.current
    val boardConfiguration = remember(configuration) {
        object : ViewConfiguration by configuration {
            // Adjacent cells use their measured bounds for hit testing.
            override val minimumTouchTargetSize: DpSize = DpSize.Zero
        }
    }
    val valueSize = with(LocalDensity.current) {
        val fraction = (0.57f * fontScale).coerceIn(0.48f, 0.72f)
        (width / BoardSide * fraction).toSp()
    }
    val noteSize = with(LocalDensity.current) { (width / BoardSide * 0.23f).toSp() }
    val valueStyle = TextStyle(fontSize = valueSize, platformStyle = PlatformTextStyle(includeFontPadding = false))
    val noteStyle = TextStyle(fontSize = noteSize, platformStyle = PlatformTextStyle(includeFontPadding = false))
    val frame = RoundedCornerShape(6.dp)

    CompositionLocalProvider(
        LocalViewConfiguration provides boardConfiguration,
        LocalLayoutDirection provides LayoutDirection.Ltr,
    ) {
        Column(
            Modifier.width(width).aspectRatio(1f).clip(frame).drawWithContent {
                drawContent()
                for (index in 1 until BoardSide) {
                    val offset = size.width * index / BoardSide
                    val boxLine = index % BoxSide == 0
                    val color = if (boxLine) colors.outline else colors.outlineVariant
                    val lineWidth = if (boxLine) 2.dp.toPx() else 1.dp.toPx()
                    drawLine(color, Offset(offset, 0f), Offset(offset, size.height), lineWidth)
                    drawLine(color, Offset(0f, offset), Offset(size.width, offset), lineWidth)
                }
                val stroke = 2.dp.toPx()
                drawRect(
                    color = colors.outline,
                    topLeft = Offset(stroke / 2, stroke / 2),
                    size = Size(size.width - stroke, size.height - stroke),
                    style = Stroke(stroke),
                )
            },
        ) {
            repeat(BoardSide) { row ->
                Row(Modifier.fillMaxWidth().weight(1f)) {
                    repeat(BoardSide) { column ->
                        val cell = row * BoardSide + column
                        val value = game.values[cell]
                        val given = game.givens[cell] != 0
                        val notes = game.notes[cell]
                        val selected = selection == cell
                        val conflict = cell in conflicts
                        val related = selection != null &&
                            (row == selection / BoardSide || column == selection % BoardSide)
                        val background = when {
                            conflict -> colors.errorContainer
                            selected -> colors.primaryContainer
                            related -> colors.surfaceVariant
                            else -> colors.surface
                        }
                        val foreground = when {
                            conflict -> colors.onErrorContainer
                            given -> colors.onSurface
                            selected -> colors.onPrimaryContainer
                            else -> colors.primary
                        }
                        val valueDescription = when {
                            given -> stringResource(R.string.cell_given, value)
                            value != 0 -> stringResource(R.string.cell_entered, value)
                            notes != 0 -> stringResource(
                                R.string.cell_notes,
                                (1..BoardSide).filter { notes and (1 shl it) != 0 }.joinToString(),
                            )
                            else -> stringResource(R.string.cell_empty)
                        }
                        val description = stringResource(
                            R.string.cell_position, row + 1, column + 1, valueDescription,
                        )
                        val conflictDescription = stringResource(R.string.cell_conflict)
                        val selectionBorder = if (selected) {
                            Modifier.border(2.dp, if (conflict) colors.error else colors.primary)
                        } else {
                            Modifier
                        }
                        Box(
                            Modifier.weight(1f).fillMaxHeight()
                                .background(background).then(selectionBorder)
                                .focusRequester(cellFocus[cell])
                                .focusProperties { canFocus = true }
                                .onPreviewKeyEvent { event ->
                                    if (event.type != KeyEventType.KeyDown ||
                                        event.isAltPressed || event.isCtrlPressed ||
                                        event.isMetaPressed || event.isShiftPressed
                                    ) return@onPreviewKeyEvent false

                                    val neighbor = event.key.adjacentCell(cell)
                                    val digit = event.boardDigit()
                                    val erase = event.key == Key.Backspace || event.key == Key.Delete
                                    if (neighbor == null && digit == null && !erase) return@onPreviewKeyEvent false
                                    if (event.nativeKeyEvent.repeatCount > 0) return@onPreviewKeyEvent true

                                    if (neighbor != null) {
                                        if (cellFocus[neighbor].requestFocus()) onSelect(neighbor)
                                    } else if (!given && !complete) {
                                        if (digit != null) {
                                            onSelect(cell)
                                            onDigit(digit)
                                        } else if (erase) {
                                            onSelect(cell)
                                            onErase()
                                        }
                                    }
                                    true
                                }
                                .clickable(role = Role.Button) {
                                    onSelect(cell)
                                    cellFocus[cell].requestFocus()
                                }
                                .semantics {
                                    contentDescription = description
                                    this.selected = selected
                                    if (conflict) stateDescription = conflictDescription
                                },
                            contentAlignment = Alignment.Center,
                        ) {
                            if (value != 0) {
                                Text(
                                    text = value.toString(),
                                    modifier = Modifier.clearAndSetSemantics {},
                                    style = valueStyle,
                                    maxLines = 1,
                                    color = foreground,
                                    fontWeight = if (given) FontWeight.Bold else FontWeight.Medium,
                                )
                            } else if (notes != 0) {
                                Column(Modifier.fillMaxSize().padding(1.dp).clearAndSetSemantics {}) {
                                    repeat(BoxSide) { r ->
                                        Row(Modifier.fillMaxWidth().weight(1f)) {
                                            repeat(BoxSide) { c ->
                                                val note = r * BoxSide + c + 1
                                                Box(
                                                    Modifier.weight(1f).fillMaxHeight(),
                                                    contentAlignment = Alignment.Center,
                                                ) {
                                                    if (notes and (1 shl note) != 0) {
                                                        Text(
                                                            note.toString(),
                                                            style = noteStyle,
                                                            maxLines = 1,
                                                            color = foreground,
                                                        )
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun Key.adjacentCell(cell: Int): Int? = when (this) {
    Key.DirectionLeft -> (cell - 1).takeIf { cell % BoardSide > 0 }
    Key.DirectionRight -> (cell + 1).takeIf { cell % BoardSide < BoardSide - 1 }
    Key.DirectionUp -> (cell - BoardSide).takeIf { cell >= BoardSide }
    Key.DirectionDown -> (cell + BoardSide).takeIf { cell < BoardSide * (BoardSide - 1) }
    else -> null
}

private fun KeyEvent.boardDigit(): Int? = when (val keyCode = nativeKeyEvent.keyCode) {
    in AndroidKeyEvent.KEYCODE_1..AndroidKeyEvent.KEYCODE_9 -> keyCode - AndroidKeyEvent.KEYCODE_0
    in AndroidKeyEvent.KEYCODE_NUMPAD_1..AndroidKeyEvent.KEYCODE_NUMPAD_9 -> keyCode - AndroidKeyEvent.KEYCODE_NUMPAD_0
    else -> null
}

@Composable
private fun PuzzleControls(
    noteMode: Boolean,
    canEnterDigit: Boolean,
    canErase: Boolean,
    canUndo: Boolean,
    columns: Int,
    onDigit: (Int) -> Unit,
    onNoteMode: () -> Unit,
    onErase: () -> Unit,
    onUndo: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(controlGap)) {
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            (1..BoardSide).chunked(columns).forEach { digits ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    digits.forEach { digit ->
                        FilledTonalButton(
                            onClick = { onDigit(digit) },
                            enabled = canEnterDigit,
                            modifier = Modifier.weight(1f).heightIn(min = minimumControlHeight),
                            shape = RoundedCornerShape(10.dp),
                            contentPadding = PaddingValues(4.dp),
                        ) {
                            Text(digit.toString(), style = MaterialTheme.typography.titleLarge)
                        }
                    }
                    repeat(columns - digits.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
        Row(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            FilterChip(
                selected = noteMode,
                onClick = onNoteMode,
                modifier = Modifier.weight(1f).heightIn(min = minimumControlHeight),
                label = {
                    Text(
                        stringResource(R.string.notes),
                        modifier = Modifier.fillMaxWidth(),
                        textAlign = TextAlign.Center,
                    )
                },
            )
            TextButton(
                onClick = onErase,
                enabled = canErase,
                modifier = Modifier.weight(1f).heightIn(min = minimumControlHeight),
                contentPadding = PaddingValues(4.dp),
            ) {
                Text(stringResource(R.string.erase), textAlign = TextAlign.Center)
            }
            TextButton(
                onClick = onUndo,
                enabled = canUndo,
                modifier = Modifier.weight(1f).heightIn(min = minimumControlHeight),
                contentPadding = PaddingValues(4.dp),
            ) {
                Text(stringResource(R.string.undo), textAlign = TextAlign.Center)
            }
        }
    }
}
