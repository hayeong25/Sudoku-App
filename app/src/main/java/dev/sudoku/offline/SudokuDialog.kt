package dev.sudoku.offline

import android.view.View
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.absoluteOffset
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.AlertDialogDefaults
import androidx.compose.material3.BasicAlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.DialogProperties
import kotlin.math.roundToInt

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
internal fun SudokuAlertDialog(
    separatingHinge: IntRect?,
    onDismissRequest: () -> Unit,
    confirmButton: @Composable () -> Unit,
    title: @Composable (() -> Unit)? = null,
    text: @Composable (() -> Unit)? = null,
    dismissButton: @Composable (() -> Unit)? = null,
) {
    if (separatingHinge == null) {
        AlertDialog(
            onDismissRequest = onDismissRequest,
            confirmButton = confirmButton,
            title = title,
            text = if (text == null) null else ({ ScrollableDialogBody(text) }),
            dismissButton = dismissButton,
        )
        return
    }

    val activityView = LocalView.current
    BasicAlertDialog(
        onDismissRequest = onDismissRequest,
        modifier = Modifier.fillMaxSize(),
        properties = DialogProperties(
            dismissOnClickOutside = false,
            usePlatformDefaultWidth = false,
            decorFitsSystemWindows = false,
        ),
    ) {
        val dialogView = LocalView.current
        val density = LocalDensity.current
        var safeBounds by remember { mutableStateOf<IntRect?>(null) }
        Box(Modifier.fillMaxSize()) {
            Box(Modifier.matchParentSize().pointerInput(onDismissRequest) {
                detectTapGestures(onTap = { onDismissRequest() })
            })
            Box(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
                Box(
                    modifier = Modifier.fillMaxSize().onGloballyPositioned coordinatesChanged@{ coordinates ->
                        val windowPosition = coordinates.positionInWindow()
                        if (!windowPosition.x.isFinite() || !windowPosition.y.isFinite()) return@coordinatesChanged
                        val origin = dialogView.windowOrigin() - activityView.windowOrigin()
                        val left = origin.x + windowPosition.x.roundToInt()
                        val top = origin.y + windowPosition.y.roundToInt()
                        safeBounds = IntRect(left, top, left + coordinates.size.width, top + coordinates.size.height)
                    },
                    contentAlignment = AbsoluteAlignment.TopLeft,
                ) paneHost@{
                    val bounds = safeBounds ?: return@paneHost
                    val pane = sudokuPane(bounds, separatingHinge)
                    if (pane.width <= 0 || pane.height <= 0) return@paneHost
                    Box(
                        modifier = Modifier
                            .absoluteOffset { IntOffset(pane.left - bounds.left, pane.top - bounds.top) }
                            .size(with(density) { pane.width.toDp() }, with(density) { pane.height.toDp() })
                            .padding(16.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Surface(
                            modifier = Modifier.widthIn(max = 560.dp).fillMaxWidth(),
                            shape = AlertDialogDefaults.shape,
                            color = AlertDialogDefaults.containerColor,
                            tonalElevation = AlertDialogDefaults.TonalElevation,
                        ) {
                            Column(Modifier.padding(24.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                                if (title != null) {
                                    CompositionLocalProvider(LocalContentColor provides AlertDialogDefaults.titleContentColor) {
                                        ProvideTextStyle(MaterialTheme.typography.headlineSmall, title)
                                    }
                                }
                                if (text != null) {
                                    Box(Modifier.weight(1f, fill = false)) {
                                        CompositionLocalProvider(LocalContentColor provides AlertDialogDefaults.textContentColor) {
                                            ProvideTextStyle(MaterialTheme.typography.bodyMedium) {
                                                ScrollableDialogBody(text)
                                            }
                                        }
                                    }
                                }
                                FlowRow(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                                    verticalArrangement = Arrangement.spacedBy(4.dp),
                                ) {
                                    dismissButton?.invoke()
                                    confirmButton()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ScrollableDialogBody(content: @Composable () -> Unit) {
    Column(Modifier.verticalScroll(rememberScrollState())) { content() }
}

private fun View.windowOrigin(): IntOffset {
    val screen = IntArray(2)
    val window = IntArray(2)
    getLocationOnScreen(screen)
    getLocationInWindow(window)
    return IntOffset(screen[0] - window[0], screen[1] - window[1])
}
