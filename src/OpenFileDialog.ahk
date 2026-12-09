#Requires AutoHotkey v2.0

; Opens a Windows file dialog with multiple custom filters.
; Owner can be a GUI object or window handle. Filters accepts ordered pairs, a Map, or an object.
; Patterns are added to the filter description unless already present.
; Options defaults to multiselect, existing files, existing paths, and no directory change.
; FilterIndex selects the initially active filter (1-based).
; Returns {FilePaths: [...], FilterIndex: n}, or false when canceled.
;
; Example:
; filters := [["Images", "*.png;*.jpg"], ["All Files", "*.*"]]
; result := OpenFileDialog(myGui, "Select Files", filters)
; if IsObject(result)
;     for path in result.FilePaths
;         MsgBox(path)
OpenFileDialog(Owner := 0, Title := "Open Files", Filters := "", InitialDir := "", Options := 0x00081A08, FilterIndex := 1) {
	filterEntries := []
	if IsObject(Filters) {
		if (Type(Filters) = "Array") {
			for entry in Filters {
				if (entry.Length < 2)
					throw Error("Each file filter must contain a description and pattern.")
				OpenFileDialog_AddFilter(filterEntries, entry[1], entry[2])
			}
		} else if (Type(Filters) = "Map") {
			for description, patterns in Filters
				OpenFileDialog_AddFilter(filterEntries, description, patterns)
		} else {
			for description, patterns in Filters.OwnProps()
				OpenFileDialog_AddFilter(filterEntries, description, patterns)
		}
	}
	if (filterEntries.Length = 0)
		filterEntries.Push(["All Files (*.*)", "*.*"])

	filterChars := 1
	for entry in filterEntries
		filterChars += StrLen(entry[1]) + StrLen(entry[2]) + 2
	filterBuffer := Buffer(filterChars * 2, 0)
	offset := 0
	for entry in filterEntries {
		StrPut(entry[1], filterBuffer.Ptr + offset, StrLen(entry[1]) + 1, "UTF-16")
		offset += (StrLen(entry[1]) + 1) * 2
		StrPut(entry[2], filterBuffer.Ptr + offset, StrLen(entry[2]) + 1, "UTF-16")
		offset += (StrLen(entry[2]) + 1) * 2
	}

	fileBuffer := Buffer(262144 * 2, 0)
	titleBuffer := 0
	if (Title != "") {
		titleBuffer := Buffer(StrPut(Title, "UTF-16") * 2, 0)
		StrPut(Title, titleBuffer, "UTF-16")
	}
	initialDirBuffer := 0
	if (InitialDir != "") {
		if !DirExist(InitialDir)
			throw Error("Initial directory does not exist: " InitialDir)
		initialDirBuffer := Buffer(StrPut(InitialDir, "UTF-16") * 2, 0)
		StrPut(InitialDir, initialDirBuffer, "UTF-16")
	}

	is64Bit := A_PtrSize = 8
	ofn := Buffer(is64Bit ? 152 : 88, 0)
	NumPut("UInt", ofn.Size, ofn, 0)
	ownerHwnd := IsObject(Owner) ? Owner.Hwnd : Owner
	NumPut("Ptr", ownerHwnd, ofn, is64Bit ? 8 : 4)
	NumPut("Ptr", filterBuffer.Ptr, ofn, is64Bit ? 24 : 12)
	NumPut("UInt", FilterIndex, ofn, is64Bit ? 44 : 24)
	NumPut("Ptr", fileBuffer.Ptr, ofn, is64Bit ? 48 : 28)
	NumPut("UInt", fileBuffer.Size // 2, ofn, is64Bit ? 56 : 32)
	if (initialDirBuffer)
		NumPut("Ptr", initialDirBuffer.Ptr, ofn, is64Bit ? 80 : 44)
	if (titleBuffer)
		NumPut("Ptr", titleBuffer.Ptr, ofn, is64Bit ? 88 : 48)
	NumPut("UInt", Options, ofn, is64Bit ? 96 : 52)

	if !DllCall("Comdlg32\GetOpenFileNameW", "Ptr", ofn, "Int") {
		errorCode := DllCall("Comdlg32\CommDlgExtendedError", "UInt")
		if errorCode
			throw Error(Format("Windows file dialog error 0x{1:X}.", errorCode))
		return false
	}

	first := StrGet(fileBuffer.Ptr, fileBuffer.Size // 2, "UTF-16")
	if (first = "")
		return false
	offset := (StrLen(first) + 1) * 2
	next := StrGet(fileBuffer.Ptr + offset, (fileBuffer.Size - offset) // 2, "UTF-16")
	filePaths := []
	if (next = "") {
		filePaths.Push(first)
	} else {
		directory := RTrim(first, "\")
		while (next != "") {
			filePaths.Push(directory "\" next)
			offset += (StrLen(next) + 1) * 2
			next := StrGet(fileBuffer.Ptr + offset, (fileBuffer.Size - offset) // 2, "UTF-16")
		}
	}

	filterIndex := NumGet(ofn, is64Bit ? 44 : 24, "UInt")
	return { FilePaths: filePaths, FilterIndex: filterIndex }
}

OpenFileDialog_AddFilter(filterEntries, description, patterns) {
	description := Trim(String(description))
	patterns := Trim(StrReplace(patterns, "`n", ";"))
	if (patterns = "")
		throw Error("File filter patterns cannot be empty.")
	if (description = "")
		description := "Files"
	patternDisplay := StrReplace(patterns, ";", "; ")
	if !InStr(description, patternDisplay)
		description .= " (" patternDisplay ")"
	filterEntries.Push([description, patterns])
}
