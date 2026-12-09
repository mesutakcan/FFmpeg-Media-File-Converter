; Status icons for the conversion list, drawn in memory with GDI+ at the system small-icon size:
; wait (blue), progress (yellow), ok (green), error (red).
; LoadStatusIcons creates a small-icon ImageList, assigns it to the ListView and returns
; a Map of icon name -> 1-based image index. The Map is empty when creating the icons fails.
LoadStatusIcons(LV) {
	icons := Map()
	colors := [
		["wait", 0xFF2478FF],
		["progress", 0xFFFFBF00],
		["ok", 0xFF09D33B],
		["error", 0xFFF0220F]
	]
	size := DllCall("GetSystemMetrics", "Int", 49, "Int")
	himl := DllCall("comctl32\ImageList_Create", "Int", size, "Int", size, "UInt", 0x20, "Int", colors.Length, "Int", 1, "Ptr")
	if !himl
		return icons

	DllCall("LoadLibrary", "Str", "gdiplus")
	token := 0
	startupInput := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
	NumPut("UInt", 1, startupInput, 0)
	if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &token, "Ptr", startupInput, "Ptr", 0, "Int") != 0) {
		DllCall("comctl32\ImageList_Destroy", "Ptr", himl)
		return icons
	}

	for item in colors {
		hIcon := StatusIcons_DrawCircle(size, item[2])
		if !hIcon
			continue
		index := DllCall("comctl32\ImageList_ReplaceIcon", "Ptr", himl, "Int", -1, "Ptr", hIcon, "Int")
		DllCall("DestroyIcon", "Ptr", hIcon)
		if (index >= 0)
			icons[item[1]] := index + 1
	}
	DllCall("gdiplus\GdiplusShutdown", "Ptr", token)

	if !icons.Count {
		DllCall("comctl32\ImageList_Destroy", "Ptr", himl)
		return icons
	}
	LV.SetImageList(himl, 1)
	return icons
}

; Draws an anti-aliased filled circle on a transparent ARGB bitmap and returns it as an HICON.
StatusIcons_DrawCircle(size, argb) {
	bitmap := 0
	graphics := 0
	brush := 0
	hIcon := 0
	if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", size, "Int", size, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bitmap, "Int") != 0)
		return 0
	DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bitmap, "Ptr*", &graphics)
	DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", graphics, "Int", 4)
	DllCall("gdiplus\GdipGraphicsClear", "Ptr", graphics, "UInt", 0)
	DllCall("gdiplus\GdipCreateSolidFill", "UInt", argb, "Ptr*", &brush)
	pad := Max(1, Round(size / 16))
	diameter := size - 2 * pad
	DllCall("gdiplus\GdipFillEllipse", "Ptr", graphics, "Ptr", brush, "Float", pad, "Float", pad, "Float", diameter, "Float", diameter)
	DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", bitmap, "Ptr*", &hIcon)
	DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush)
	DllCall("gdiplus\GdipDeleteGraphics", "Ptr", graphics)
	DllCall("gdiplus\GdipDisposeImage", "Ptr", bitmap)
	return hIcon
}
