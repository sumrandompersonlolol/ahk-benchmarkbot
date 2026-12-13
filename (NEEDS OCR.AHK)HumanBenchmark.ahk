#Requires AutoHotkey v2.0
#Include OCR.ahk
SetTitleMatchMode 2
ProcessSetPriority "High"
CoordMode "Pixel", "Screen"
CoordMode "Mouse", "Screen"

global boxX := 250, boxY := 515, boxW := 1420, boxH := 270
global targetColor := 0x1E3F5A
global step := 0, x1 := 0, y1 := 0
global isLooping := false

global seqStep := 0, seqX1 := 0, seqY1 := 0
global gridX := [0,0,0, 0,0,0, 0,0,0]
global gridY := [0,0,0, 0,0,0, 0,0,0]
global seqRunning := false

Esc::Reload

FastSnapClick(x, y) {
    DllCall("SetCursorPos", "Int", x, "Int", y)
    DllCall("mouse_event", "UInt", 0x0002, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
    DllCall("mouse_event", "UInt", 0x0004, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
}

F6:: {
    global boxX, boxY, boxW, boxH, step, x1, y1
    MouseGetPos &mx, &my

    if (step = 0) {
        x1 := mx, y1 := my
        step := 1
        ToolTip("Top-left saved! Move to BOTTOM-RIGHT and press F6.")
    } else {
        boxX := Min(x1, mx)
        boxY := Min(y1, my)
        boxW := Abs(mx - x1)
        boxH := Abs(my - y1)
        step := 0
        ToolTip()
        ShowBoxPreview()
    }
}

^Up:: {
    global boxH := Max(20, boxH - 10)
    ShowBoxPreview()
}
^Down:: {
    global boxH += 10
    ShowBoxPreview()
}
^Left:: {
    global boxW := Max(50, boxW - 20)
    ShowBoxPreview()
}
^Right:: {
    global boxW += 20
    ShowBoxPreview()
}

ShowBoxPreview() {
    global boxX, boxY, boxW, boxH
    preview := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
    preview.BackColor := "FF0000"
    preview.Show("x" boxX " y" boxY " w" boxW " h" boxH " NoActivate")
    WinSetRegion("0-0 " boxW "-0 " boxW "-" boxH " 0-" boxH " 0-0 3-3 " (boxW-3) "-3 " (boxW-3) "-" (boxH-3) " 3-" (boxH-3) " 3-3", preview.Hwnd)
    ToolTip("Box: X=" boxX " Y=" boxY " W=" boxW " H=" boxH)
    SetTimer(() => (preview.Destroy(), ToolTip()), -1500)
}

F9:: {
    result := OCR.FromRect(boxX, boxY, boxW, boxH)
    MsgBox("OCR Captured (" StrLen(result.Text) " chars):`n`n" result.Text)
}

RunOCRBurst(addTrailingSpace := false, shouldClick := true) {
    global boxX, boxY, boxW, boxH

    result := OCR.FromRect(boxX, boxY, boxW, boxH)
    cleanText := result.Text
    cleanText := StrReplace(cleanText, "·", " ")
    cleanText := StrReplace(cleanText, "␣", " ")
    cleanText := StrReplace(cleanText, "`r`n", " ")
    cleanText := StrReplace(cleanText, "`n", " ")
    cleanText := StrReplace(cleanText, "’", "'")
    cleanText := StrReplace(cleanText, "‘", "'")
    cleanText := StrReplace(cleanText, "“", '"')
    cleanText := StrReplace(cleanText, "”", '"')
    cleanText := StrReplace(cleanText, "—", "-")
    cleanText := StrReplace(cleanText, "–", "-")

    cleanText := RegExReplace(cleanText, "(^|\s)l(\s|'|’)", "$1I$2")
    cleanText := RegExReplace(cleanText, "^[\|\[\]\(\)]+", "")

    while InStr(cleanText, "  ")
        cleanText := StrReplace(cleanText, "  ", " ")

    cleanText := Trim(cleanText)
    if (cleanText = "")
        return false

    if (addTrailingSpace)
        cleanText .= " "

    if (shouldClick) {
        Click (boxX + boxW // 2), (boxY + boxH // 2)
        Sleep 80
    }

    DllCall("winmm\timeBeginPeriod", "UInt", 1)

    SendInput "{Text}" SubStr(cleanText, 1, 1)
    DllCall("Sleep", "UInt", 20)

    restText := SubStr(cleanText, 2)
    Loop Parse, restText {
        SendInput "{Text}" A_LoopField
        DllCall("Sleep", "UInt", 1)
    }

    DllCall("winmm\timeEndPeriod", "UInt", 1)
    return true
}

F8:: {
    RunOCRBurst(false, true)
}

F10:: {
    global isLooping, boxX, boxY, boxW, boxH
    isLooping := !isLooping

    if (isLooping) {
        Click (boxX + boxW // 2), (boxY + boxH // 2)
        Sleep 80
        ToolTip("Continuous OCR Loop: ON (Press F10 or Esc to stop)")

        while (isLooping) {
            if (!RunOCRBurst(true, false)) {
                isLooping := false
                break
            }
            Sleep 220
        }
        ToolTip()
    } else {
        ToolTip()
    }
}

F2:: {
    global targetColor
    MouseGetPos &mx, &my
    targetColor := PixelGetColor(mx, my)
    ToolTip("Target Color Locked: " targetColor)
    SetTimer(() => ToolTip(), -1500)
}

F3:: {
    global targetColor
    ; Tightened native C++ scan zone (36% fewer pixels than 200..1720)
    areaX1 := 320, areaY1 := 250
    areaX2 := 1600, areaY2 := 790

    DllCall("winmm\timeBeginPeriod", "UInt", 1)

    ; Click starter target immediately
    MouseGetPos &lastX, &lastY
    FastSnapClick(lastX, lastY)

    targetsHit := 1
    failsafe := 0

    while (targetsHit < 31 && failsafe < 1500) {
        ; Single native C++ PixelSearch with zero artificial Sleep delays
        if PixelSearch(&foundX, &foundY, areaX1, areaY1, areaX2, areaY2, targetColor, 24) {
            hitX := foundX + 18
            hitY := foundY + 18

            if (Abs(hitX - lastX) > 55 || Abs(hitY - lastY) > 55) {
                FastSnapClick(hitX, hitY)
                lastX := hitX
                lastY := hitY
                targetsHit++
                failsafe := 0
            } else {
                failsafe++
            }
        } else {
            failsafe++
        }
    }

    DllCall("winmm\timeEndPeriod", "UInt", 1)
}
F4:: {
    MouseGetPos &targetX, &targetY
    DllCall("winmm\timeBeginPeriod", "UInt", 1)
    hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    ToolTip() ; Clear any active tooltips before polling

    Loop 5 {
        round := A_Index

        ; 1. Click to start the round (screen turns red)
        FastSnapClick(targetX, targetY)
        DllCall("Sleep", "UInt", 200)

        ; 2. Snapshot the exact raw 24-bit RED pixel value once
        redBGR := DllCall("GetPixel", "Ptr", hdc, "Int", targetX, "Int", targetY, "UInt")

        ; 3. Tightest possible C-speed integer comparison (fires the instant red changes to green)
        while (DllCall("GetPixel", "Ptr", hdc, "Int", targetX, "Int", targetY, "UInt") = redBGR) {
        }

        ; 4. Instant click (no SetCursorPos overhead since mouse is already parked on targetX, targetY)
        DllCall("mouse_event", "UInt", 0x0002, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
        DllCall("mouse_event", "UInt", 0x0004, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)

        if (round < 5)
            DllCall("Sleep", "UInt", 650)
    }

    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
    DllCall("winmm\timeEndPeriod", "UInt", 1)
    ToolTip("Done! 5 rounds complete.")
    SetTimer(() => ToolTip(), -1500)
}
SeqClick(x, y) {
    DllCall("SetCursorPos", "Int", x, "Int", y)
    DllCall("mouse_event", "UInt", 0x0002, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
    DllCall("Sleep", "UInt", 1)
    DllCall("mouse_event", "UInt", 0x0004, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
}
F1:: {
    global seqStep, seqX1, seqY1, gridX, gridY
    MouseGetPos &mx, &my

    if (seqStep = 0) {
        seqX1 := mx, seqY1 := my
        seqStep := 1
        ToolTip("Tile 1 (Top-Left) saved! Move to center of Tile 9 (Bottom-Right) and press F1.")
    } else {
        colStep := (mx - seqX1) / 2
        rowStep := (my - seqY1) / 2

        idx := 1
        Loop 3 {
            r := A_Index - 1
            Loop 3 {
                c := A_Index - 1
                gridX[idx] := Round(seqX1 + c * colStep)
                gridY[idx] := Round(seqY1 + r * rowStep)
                idx++
            }
        }
        seqStep := 0
        ToolTip("3x3 Grid Locked! Press F5 to start.")
        SetTimer(() => ToolTip(), -2500)
    }
}

F5:: {
    global gridX, gridY, seqRunning
    if (gridX[1] = 0) {
        MsgBox("Calibrate the 3x3 grid first! Hover Top-Left tile -> F1, then Bottom-Right tile -> F1.")
        return
    }

    seqRunning := !seqRunning
    if (!seqRunning) {
        ToolTip()
        return
    }

    DllCall("winmm\timeBeginPeriod", "UInt", 1)
    hdc := DllCall("GetDC", "Ptr", 0, "Ptr")

    while (seqRunning) {
        ToolTip("Watching sequence... (Press Esc to stop)")
        sequence := []
        seqText := ""
        lastLit := 0
        idleTicks := 0

        while (seqRunning) {
            litTile := 0
            Loop 9 {
                bgr := DllCall("GetPixel", "Ptr", hdc, "Int", gridX[A_Index], "Int", gridY[A_Index], "UInt")
                r := bgr & 0xFF, g := (bgr >> 8) & 0xFF, b := (bgr >> 16) & 0xFF

                if ((r < 50 && g < 50 && b < 50) || (r > 220 && g > 220 && b > 220)) {
                    litTile := A_Index
                    break
                }
            }

            if (litTile > 0) {
                idleTicks := 0
                if (litTile != lastLit) {
                    sequence.Push(litTile)
                    seqText .= litTile " "
                    ToolTip("Saw: " seqText)
                    lastLit := litTile
                }
            } else {
                lastLit := 0
                if (sequence.Length > 0) {
                    idleTicks++
                    if (idleTicks >= 22)
                        break
                }
            }
            DllCall("Sleep", "UInt", 5)
        }

        if (!seqRunning)
            break

        ToolTip("Replaying: " seqText)
        for tile in sequence {
            if (!seqRunning)
                break
            SeqClick(gridX[tile], gridY[tile])
            DllCall("Sleep", "UInt", 2)
        }

        DllCall("Sleep", "UInt", 250)
    }

    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
    DllCall("winmm\timeEndPeriod", "UInt", 1)
    ToolTip()
}