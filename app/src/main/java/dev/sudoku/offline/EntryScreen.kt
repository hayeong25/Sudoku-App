package dev.sudoku.offline

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.dp

@Composable
internal fun EntryScreen(
    separatingHinge: IntRect?,
    canContinue: Boolean,
    onContinue: () -> Unit,
    onChooseDifficulty: (SudokuDifficulty) -> Unit,
    onShowPrivacy: () -> Unit,
    animateEntrance: Boolean = true,
    onEntranceStarted: () -> Unit = {},
) {
    val shouldAnimate = remember { animateEntrance }
    val entrance = remember { Animatable(if (shouldAnimate) 0f else 1f) }
    LaunchedEffect(Unit) {
        if (shouldAnimate) {
            onEntranceStarted()
            entrance.animateTo(1f, tween(durationMillis = 1050))
        }
    }

    SudokuViewport(separatingHinge, Modifier.padding(horizontal = 20.dp)) {
        val compact = maxHeight < 400.dp
        val spacing = if (compact) 12.dp else 20.dp
        val artHeight = if (maxHeight < 580.dp) 100.dp else 144.dp
        Column(
            modifier = Modifier
                .align(Alignment.Center)
                .widthIn(max = 416.dp)
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(vertical = spacing),
            verticalArrangement = Arrangement.spacedBy(spacing),
        ) {
            Column(
                modifier = Modifier.graphicsLayer {
                    alpha = 0.4f + 0.6f * entrance.value
                    translationY = 16.dp.toPx() * (1f - entrance.value)
                },
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                if (!compact) {
                    EntryBoardArt(Modifier.fillMaxWidth().height(artHeight))
                }
                val typography = MaterialTheme.typography
                val titleStyle = if (compact) typography.headlineMedium else typography.displayMedium
                Text(
                    stringResource(R.string.app_name),
                    modifier = Modifier.semantics { heading() },
                    color = MaterialTheme.colorScheme.onBackground,
                    style = titleStyle.copy(
                        fontFamily = FontFamily.Serif,
                        fontWeight = FontWeight.SemiBold,
                    ),
                )
            }
            if (canContinue) {
                Button(
                    onClick = onContinue,
                    modifier = Modifier.fillMaxWidth().heightIn(min = 52.dp),
                    shape = RoundedCornerShape(14.dp),
                ) {
                    Text(stringResource(R.string.continue_game))
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(
                    stringResource(R.string.choose_difficulty),
                    modifier = Modifier.padding(bottom = 2.dp).semantics { heading() },
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    style = MaterialTheme.typography.titleMedium,
                )
                for (difficulty in SudokuDifficulty.entries) {
                    EntryDifficultyButton(difficulty) { onChooseDifficulty(difficulty) }
                }
            }
            TextButton(onClick = onShowPrivacy, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                Text(stringResource(R.string.privacy_title))
            }
        }
    }
}

@Composable
private fun EntryDifficultyButton(difficulty: SudokuDifficulty, onClick: () -> Unit) {
    val label = when (difficulty) {
        SudokuDifficulty.EASY -> R.string.difficulty_easy
        SudokuDifficulty.MEDIUM -> R.string.difficulty_medium
        SudokuDifficulty.HARD -> R.string.difficulty_hard
    }
    val colors = MaterialTheme.colorScheme
    OutlinedButton(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth().heightIn(min = 52.dp),
        shape = RoundedCornerShape(14.dp),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 10.dp),
        border = BorderStroke(1.dp, colors.outlineVariant),
        colors = ButtonDefaults.outlinedButtonColors(
            containerColor = colors.surface,
            contentColor = colors.onSurface,
        ),
    ) {
        Row(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                stringResource(label),
                modifier = Modifier.weight(1f),
                style = MaterialTheme.typography.titleMedium,
            )
            Canvas(Modifier.size(width = 24.dp, height = 18.dp)) {
                repeat(3) { index ->
                    val height = size.height * (index + 2) / 4f
                    drawRoundRect(
                        color = if (index <= difficulty.ordinal) colors.primary else colors.outlineVariant,
                        topLeft = Offset(size.width * index / 3f, size.height - height),
                        size = Size(size.width / 5f, height),
                        cornerRadius = CornerRadius(2.dp.toPx()),
                    )
                }
            }
        }
    }
}

@Composable
private fun EntryBoardArt(modifier: Modifier) {
    val colors = MaterialTheme.colorScheme
    Canvas(
        modifier
            .clip(RoundedCornerShape(24.dp))
            .background(Brush.horizontalGradient(listOf(colors.secondaryContainer, colors.primaryContainer))),
    ) {
        val side = minOf(size.width, size.height) * 0.72f
        val cell = side / 9f
        val start = Offset((size.width - side) / 2f, (size.height - side) / 2f)
        val shade = colors.primary.copy(alpha = 0.16f)
        drawCircle(shade, radius = size.height * 0.85f, center = Offset(size.width, 0f))
        drawCircle(shade, radius = size.height * 0.58f, center = Offset(0f, size.height))
        drawRoundRect(
            colors.surface,
            topLeft = start - Offset(5.dp.toPx(), 5.dp.toPx()),
            size = Size(side + 10.dp.toPx(), side + 10.dp.toPx()),
            cornerRadius = CornerRadius(8.dp.toPx()),
        )
        for ((column, row) in listOf(0 to 2, 1 to 0, 2 to 5, 3 to 7, 4 to 4, 6 to 1, 7 to 6, 8 to 3)) {
            drawRect(
                color = if (column == 4) colors.primary else colors.primaryContainer,
                topLeft = start + Offset(column * cell, row * cell),
                size = Size(cell, cell),
            )
        }
        repeat(10) { index ->
            val strong = index % 3 == 0
            val line = if (strong) colors.primary else colors.outlineVariant
            val stroke = (if (strong) 1.2.dp else 0.55.dp).toPx()
            val offset = index * cell
            drawLine(line, start + Offset(0f, offset), start + Offset(side, offset), stroke)
            drawLine(line, start + Offset(offset, 0f), start + Offset(offset, side), stroke)
        }
    }
}
