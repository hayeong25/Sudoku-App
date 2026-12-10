package dev.sudoku.offline

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.dp

@Composable
internal fun EntryScreen(
    separatingHinge: IntRect?,
    canContinue: Boolean,
    onContinue: () -> Unit,
    onChooseDifficulty: (SudokuDifficulty) -> Unit,
    onShowPrivacy: () -> Unit,
) {
    SudokuViewport(separatingHinge, Modifier.padding(16.dp)) {
        Column(
            modifier = Modifier.align(Alignment.Center).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(stringResource(R.string.choose_difficulty))
            if (canContinue) {
                Button(onClick = onContinue, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.continue_game))
                }
            }
            for (difficulty in SudokuDifficulty.entries) {
                val label = when (difficulty) {
                    SudokuDifficulty.EASY -> R.string.difficulty_easy
                    SudokuDifficulty.MEDIUM -> R.string.difficulty_medium
                    SudokuDifficulty.HARD -> R.string.difficulty_hard
                }
                Button(onClick = { onChooseDifficulty(difficulty) }, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(label))
                }
            }
            TextButton(onClick = onShowPrivacy) { Text(stringResource(R.string.privacy_title)) }
        }
    }
}
