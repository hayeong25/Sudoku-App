package dev.sudoku.offline

import android.view.KeyEvent
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.layout.positionOnScreen
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.IntRect
import androidx.test.platform.app.InstrumentationRegistry
import kotlin.math.roundToInt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class SudokuDialogTest {
    @get:Rule
    val compose = createComposeRule()

    @Test
    fun verticalHingeAlertUsesTheRightPaneAndBackDismissesIt() {
        val fixture = showFoldedDialog(vertical = true)

        compose.onNode(isDialog()).assertExists()
        compose.onNodeWithText("Puzzle options").assertIsDisplayed()
        compose.onNodeWithText("Cancel").assertIsDisplayed().assertHasClickAction()
        compose.onNodeWithText("Continue").assertIsDisplayed().assertHasClickAction()
        compose.runOnIdle {
            assertTrue(fixture.titleScreen.x >= fixture.paneBoundary)
            assertTrue(fixture.actionScreen.x >= fixture.paneBoundary)
        }

        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle {
            assertEquals(1, fixture.dismissals)
            assertEquals(0, fixture.confirmations)
        }
    }

    @Test
    fun horizontalFoldAlertUsesTheLowerPaneAndConfirmsAnAction() {
        val fixture = showFoldedDialog(vertical = false)

        compose.onNode(isDialog()).assertExists()
        compose.onNodeWithText("Help for this puzzle").assertIsDisplayed()
        val confirm = compose.onNodeWithText("Continue").assertIsDisplayed().assertHasClickAction()
        compose.runOnIdle {
            assertTrue(fixture.titleScreen.y >= fixture.paneBoundary)
            assertTrue(fixture.actionScreen.y >= fixture.paneBoundary)
        }

        confirm.performClick()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle {
            assertEquals(0, fixture.dismissals)
            assertEquals(1, fixture.confirmations)
        }
    }

    @Test
    fun foldedDialogKeepsTheEndOfLongWarningsReachable() {
        showFoldedDialog(vertical = false) {
            Column {
                repeat(60) { Text("Warning line ${it + 1}") }
                Text("Starting over removes saved progress.")
            }
        }

        val warningEnd = compose.onNodeWithText("Starting over removes saved progress.")
        warningEnd.assertIsNotDisplayed()
        warningEnd.performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("Continue").assertIsDisplayed()
    }

    private fun showFoldedDialog(
        vertical: Boolean,
        body: @Composable () -> Unit = { Text("Help for this puzzle") },
    ): DialogFixture {
        val fixture = DialogFixture()
        compose.setContent {
            Box(Modifier.fillMaxSize().onGloballyPositioned { coordinates ->
                val window = coordinates.positionInWindow()
                val screen = coordinates.positionOnScreen()
                val left = window.x.roundToInt()
                val top = window.y.roundToInt()
                val width = coordinates.size.width
                val height = coordinates.size.height
                if (vertical) {
                    val seam = width / 3
                    fixture.paneBoundary = screen.x + seam + 16
                    fixture.hinge = IntRect(left + seam, top, left + seam + 16, top + height)
                } else {
                    val seam = height / 3
                    fixture.paneBoundary = screen.y + seam
                    fixture.hinge = IntRect(left, top + seam, left + width, top + seam)
                }
            }) {
                val hinge = fixture.hinge
                if (hinge != null && fixture.open) {
                    SudokuAlertDialog(
                        separatingHinge = hinge,
                        onDismissRequest = {
                            fixture.dismissals++
                            fixture.open = false
                        },
                        title = {
                            Text("Puzzle options", Modifier.onGloballyPositioned {
                                fixture.titleScreen = it.positionOnScreen()
                            })
                        },
                        text = body,
                        dismissButton = {
                            TextButton(onClick = { fixture.open = false }) { Text("Cancel") }
                        },
                        confirmButton = {
                            TextButton(
                                onClick = {
                                    fixture.confirmations++
                                    fixture.open = false
                                },
                                modifier = Modifier.onGloballyPositioned {
                                    fixture.actionScreen = it.positionOnScreen()
                                },
                            ) { Text("Continue") }
                        },
                    )
                }
            }
        }
        return fixture
    }

    private class DialogFixture {
        var open by mutableStateOf(true)
        var hinge by mutableStateOf<IntRect?>(null)
        var paneBoundary = 0f
        var titleScreen = Offset.Unspecified
        var actionScreen = Offset.Unspecified
        var dismissals = 0
        var confirmations = 0
    }
}
