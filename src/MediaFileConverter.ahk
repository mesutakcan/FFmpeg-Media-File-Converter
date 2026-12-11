/*
FFmpeg Media File Converter
Open source utility that converts media files using FFmpeg.
=============================
v2.0.3
11/12/2026
=============================
Mesut Akcan
makcan@gmail.com
youtube.com/mesutakcan
mesutakcan.blogspot.com
*/
#Requires AutoHotkey v2.0

;@Ahk2Exe-SetName FFmpeg Media File Converter
;@Ahk2Exe-SetDescription Converts media files using FFmpeg
;@Ahk2Exe-SetFileVersion 2.0.3
;@Ahk2Exe-SetCopyright ©2026 Mesut Akcan
;@Ahk2Exe-SetMainIcon appicon.ico

#Include OpenFileDialog.ahk
#Include StatusIcons.ahk

if (!A_IsCompiled && FileExist("appicon.ico"))
	try TraySetIcon("appicon.ico")

appName := "FFmpeg Media File Converter"
appVer := "v2.0.3"

iniFile := ResolveIniPath()
knownFiles := Map()
rowLogs := Map()
rowOutputs := Map()
logGui := ""
lastFilterIndex := 1
margin := 10
mainGuiDim := { w: 680, h: 520 }
statusGuiDim := { w: 680, h: 420 }
isScanning := false
ffmpegNotice := ""
outputExtList := "mp3 wav flac aac m4a ogg opus wma aiff ac3 mka mp4 mkv avi mov webm wmv flv mpg ts gif jpg png bmp webp tif"

videoExtList := "mp4 mkv avi mov wmv webm m4v mpeg mpg ts mts m2ts flv 3gp ogv vob asf rm rmvb mxf"
audioExtList := "mp3 wav m4a m4b aac flac opus ogg wma aiff aif ape ac3 dts mka amr wv caf"
imageExtList := "jpg jpeg png bmp gif tif tiff webp ico heic heif avif"
mediaExts := Map()
for extList in [
	videoExtList,
	audioExtList,
	imageExtList
] {
	for extName in StrSplit(extList, " ")
		mediaExts[extName] := true
}

; FFmpeg is terminated automatically if this script exits unexpectedly.
hKillJob := DllCall("CreateJobObjectW", "Ptr", 0, "Ptr", 0, "Ptr")
if hKillJob {
	jobInfo := Buffer(A_PtrSize = 8 ? 144 : 112, 0)
	NumPut("UInt", 0x2000, jobInfo, 16)
	DllCall("SetInformationJobObject", "Ptr", hKillJob, "Int", 9, "Ptr", jobInfo, "UInt", jobInfo.Size)
}

links := {
	ffmpegDocs: "https://ffmpeg.org/ffmpeg.html",
	ffmpegFormats: "https://ffmpeg.org/ffmpeg-formats.html",
	ffmpegDownload: "https://ffmpeg.org/download.html"
}

menuTxt := {
	add: "&Add files",
	open: "O&pen",
	showInExplorer: "Show in E&xplorer",
	remove: "&Remove from list",
	clear: "&Clear list",
	convert: "C&onvert all",
	convertSelected: "Con&vert selected",
	select: "&Select all",
	deselect: "&Deselect all",
	exit: "&Exit`tAlt+F4",
	file: "&File",
	help: "&Help",
	ffmpeghlp: "&FFmpeg help",
	ffmpegformatshlp: "FF&mpeg formats help",
	download: "&Download FFmpeg",
	about: "&About"
}

convState := {
	active: false,
	cancel: false,
	paused: false,
	index: 0,
	total: 0,
	converted: 0,
	failed: 0,
	skipped: 0,
	ffmpegPath: "",
	params: "",
	ext: "",
	useSameAsSource: true,
	outputDir: "",
	outputExistPolicy: "Skip",
	pid: 0,
	hProc: 0,
	row: 0,
	rows: [],
	inputFile: "",
	outputFile: "",
	lastOutputDir: "",
	fNameExt: "",
	progressFile: "",
	logFile: "",
	lastStatus: "",
	lastPct: -1,
	lastCountText: "",
	duration: 0,
	durationTries: 0,
	usedOutputs: Map(),
	tempOutputFile: ""
}

; ---- Main gui ------------------
mainGui := Gui("+Resize +MinSize660x420", appName)
mainGui.MarginX := mainGui.MarginY := margin

; FFmpeg selection
txtFFmpeg := mainGui.AddText("xm ym+5", "&FFmpeg.exe:")
edtFFmpeg := mainGui.AddEdit("x+10 ym w350")
SetEditCue(edtFFmpeg, "Path to ffmpeg.exe")
edtFFmpeg.OnEvent("Change", OnFFmpegPathChange)

btnBrowse := mainGui.AddButton("x+5 ym", "📂")
btnBrowse.OnEvent("Click", BrowseFFmpeg)

btnFFmpegDownload := mainGui.AddButton("x+5 ym", "&Download FFmpeg")
btnFFmpegDownload.OnEvent("Click", (*) => Run(links.ffmpegDownload))

; Preset profiles
profiles := Map()
profileOrder := []
defaultProfiles := [
	{ name: "JPEG (High Quality)", ext: "jpg", params: "-frames:v 1 -q:v 2" },
	{ name: "PNG (Lossless)", ext: "png", params: "-frames:v 1 -compression_level 6" },
	{ name: "WebP (Quality 85)", ext: "webp", params: "-frames:v 1 -c:v libwebp -quality 85 -compression_level 6" },
	{ name: "WAV (PCM 16-bit)", ext: "wav", params: "-acodec pcm_s16le" },
	{ name: "MP3 (High Quality)", ext: "mp3", params: "-c:a libmp3lame -q:a 2" },
	{ name: "MP3 (192k CBR)", ext: "mp3", params: "-c:a libmp3lame -b:a 192k" },
	{ name: "AAC (M4A 192k)", ext: "m4a", params: "-c:a aac -b:a 192k" },
	{ name: "FLAC (Lossless)", ext: "flac", params: "-c:a flac" },
	{ name: "OPUS (128k)", ext: "opus", params: "-c:a libopus -b:a 128k" },
	{ name: "MP4 (H.264 + AAC)", ext: "mp4", params: "-c:v libx264 -crf 23 -c:a aac" },
	{ name: "Extract Audio (Copy)", ext: "m4a", params: "-vn -acodec copy" },
	{ name: "Remove Audio (Copy Video)", ext: "mp4", params: "-c:v copy -an" }
]
customProfileLabel := "Custom"
txtProfile := mainGui.AddText("xm y+15", "&Profile:")
ddlProfiles := mainGui.AddDropDownList("x+10 yp-4 w280")
ddlProfiles.OnEvent("Change", OnProfileSelect)
btnAddProfile := mainGui.AddButton("x+8 yp-1", "&Add")
btnAddProfile.OnEvent("Click", AddProfile)
btnEditProfile := mainGui.AddButton("x+4 yp Disabled", "&Edit")
btnEditProfile.OnEvent("Click", EditProfile)
btnDelProfile := mainGui.AddButton("x+4 yp Disabled", "&Delete")
btnDelProfile.OnEvent("Click", DeleteProfile)

txtFFmpegParams := mainGui.AddText("xm y+15", "Para&meters:")
edtFFmpegParams := mainGui.AddEdit("x+10 yp-5 w290")
edtFFmpegParams.OnEvent("Change", OnManualParamsChange)

btnFFmpegHlp := mainGui.AddButton("x+1 yp", "❓")
btnFFmpegHlp.OnEvent("Click", (*) => Run(links.ffmpegDocs))

txtOutputExt := mainGui.AddText("x+15 yp+5", "Output E&xtension:")
cmbOutputExt := mainGui.AddComboBox("x+5 yp-5 w75 r12")
cmbOutputExt.Add(StrSplit(outputExtList, " "))
cmbOutputExt.OnEvent("Change", (*) => SetTimer(OnManualParamsChange, -20))

btnFFmpegFormatHlp := mainGui.AddButton("x+1 yp", "❓")
btnFFmpegFormatHlp.OnEvent("Click", (*) => Run(links.ffmpegFormats))

txtOutputDir := mainGui.AddText("xm y+15", "Output &Folder:")
edtOutputDir := mainGui.AddEdit("x+10 yp-5 w170 Disabled")
edtOutputDir.OnEvent("Change", UpdateCommandPreview)

btnBrowseOutputDir := mainGui.AddButton("x+5 yp Disabled", "📂")
btnBrowseOutputDir.OnEvent("Click", BrowseOutputDir)

optSameAsSource := mainGui.AddCheckBox("x+10 yp+5 Checked", "Same as &source")
optSameAsSource.OnEvent("Click", ToggleSameAsSource)

txtOutputExist := mainGui.AddText("x+15 yp", "If output &exists:")
ddlOutputExist := mainGui.AddDropDownList("x+5 yp-4 w100")
ddlOutputExist.Add([
	"Skip",
	"Overwrite",
	"Auto-rename"
])
ddlOutputExist.Choose(1)
ddlOutputExist.OnEvent("Change", UpdateCommandPreview)

txtCommandPreview := mainGui.AddText("xm y+15", "Command &Preview:")
edtCommandPreview := mainGui.AddEdit("x+10 yp-5 w440 r2 Wrap ReadOnly VScroll")

; --- ListView ---
LV1 := mainGui.AddListView("Grid xm y+10 h" mainGuiDim.h - 140, [
	"File Path",
	"File Name"
])
LV1.OnEvent("ItemSelect", (*) => SetTimer(UpdateUI, -30))
LV1.OnEvent("ContextMenu", ShowContextMenu)

btnAdd := mainGui.AddButton("xm y+10", "&Add files")
btnAdd.OnEvent("Click", AddFiles)

btnRemove := mainGui.AddButton("x+10 Disabled", "&Remove from List")
btnRemove.OnEvent("Click", RemoveSelected)

btnClearList := mainGui.AddButton("x+10 Disabled", "&Clear list")
btnClearList.OnEvent("Click", ClearList)

btnConvertSelected := mainGui.AddButton("x+10 Disabled", "Convert &selected")
btnConvertSelected.OnEvent("Click", ConvertSelectedFiles)

btnConvertAll := mainGui.AddButton("x+10 Disabled", "Convert a&ll")
btnConvertAll.OnEvent("Click", ConvertFiles)

btnExit := mainGui.AddButton("x+300 yp-5", "&Exit")
btnExit.OnEvent("Click", mainGuiClose)

progressScan := mainGui.AddProgress("xm y+10 w300 h10 +0x8 Hidden")

; --- Status Bar -------
SB1 := mainGui.AddStatusBar()
SB1.SetText("You can drag and drop files.")

; --- Events ------
mainGui.OnEvent("DropFiles", DropFiles)
mainGui.OnEvent("Size", mainGuiSize)
mainGui.OnEvent("Close", mainGuiClose)

; --- Menu ---
fileMenu := Menu() ; File menu
AddMenuItems(fileMenu)
fileMenu.Add()
fileMenu.Add(menuTxt.exit, mainGuiClose)
rcMenu := Menu() ; Context menu for the ListView
AddMenuItems(rcMenu)
helpMenu := Menu() ; Help menu
helpMenu.Add(menuTxt.about, About)
helpMenu.Add()
helpMenu.Add(menuTxt.download, (*) => Run(links.ffmpegDownload))
helpMenu.Add(menuTxt.ffmpeghlp, (*) => Run(links.ffmpegDocs))
helpMenu.Add(menuTxt.ffmpegformatshlp, (*) => Run(links.ffmpegFormats))
mnuBar := MenuBar() ; Main menu bar
mnuBar.Add(menuTxt.file, fileMenu)
mnuBar.Add(menuTxt.help, helpMenu)
mainGui.MenuBar := mnuBar

;-- Tray menu ---
A_TrayMenu.Delete()
A_TrayMenu.Add(menuTxt.about, About)
A_TrayMenu.Add(menuTxt.open, (*) => mainGui.Show())
A_TrayMenu.Add()
A_TrayMenu.Add(menuTxt.exit, mainGuiClose)
A_TrayMenu.Default := menuTxt.open
A_TrayMenu.ClickCount := 2

; --------- Status gui -----------------------
statusGui := Gui("+Resize +MinSize480x300", "Conversion Status")
LV2 := statusGui.AddListView("NoSort NoSortHdr w" statusGuiDim.w - 20 " h" statusGuiDim.h - 70, [
	"File",
	"Status",
	"New File"
])
statusIcons := LoadStatusIcons(LV2)
LV2.OnEvent("DoubleClick", (LV, Row) => ShowLog(Row))
progressTxt1 := statusGui.AddText("xm y+10 w200", "File 0 of 0")
progressTxt2 := statusGui.AddText("x+0 yp w60 Right", "0%")
progressBar := statusGui.AddProgress("xm y+5 w" statusGuiDim.w - 2 * margin " h20")

btnStop := statusGui.AddButton("xm y+10", "&Stop")
btnStop.OnEvent("Click", StopButtonClick)
btnPause := statusGui.AddButton("x+10 yp w75 Disabled", "&Pause")
btnPause.OnEvent("Click", TogglePause)
btnShowLog := statusGui.AddButton("x+10 yp Disabled", "Show &Log")
btnShowLog.OnEvent("Click", ShowLogButton)
btnOpenFolder := statusGui.AddButton("x+10 yp Disabled", "Open &Folder")
btnOpenFolder.OnEvent("Click", OpenOutputFolder)
btnStatusClose := statusGui.AddButton("x+10 yp Disabled", "&Close")
btnStatusClose.OnEvent("Click", (*) => statusGuiClose())
SB2 := statusGui.AddStatusBar()
statusGui.OnEvent("Size", statusGuiSize)
statusGui.OnEvent("Close", statusGuiClose)
OnExit(CleanupOnExit)
;--------------------------------------------

; --- Add files from command line parameters ---
if A_Args.Length
	AddPaths(A_Args)

; ---- Main program start -------------------
LoadSettings()
UpdateUI()
mainGui.Show("w" mainGuiDim.w " h" mainGuiDim.h)
if (ffmpegNotice != "") {
	mainGui.Opt("+OwnDialogs")
	MsgBox(ffmpegNotice, "FFmpeg", "Iconi")
}
btnAdd.Focus()

; Add menu items to the context menu and the main menu
AddMenuItems(m) {
	global menuTxt
	m.Add(menuTxt.add, AddFiles)
	m.Add()
	m.Add(menuTxt.open, OpenSelectedFile)
	m.Add(menuTxt.showInExplorer, ShowSelectedInExplorer)
	m.Add()
	m.Add(menuTxt.select, (*) => (SelectAll(true)))
	m.Add(menuTxt.deselect, (*) => (SelectAll(false)))
	m.Add()
	m.Add(menuTxt.remove, RemoveSelected)
	m.Add(menuTxt.clear, ClearList)
	m.Add()
	m.Add(menuTxt.convertSelected, ConvertSelectedFiles)
	m.Add(menuTxt.convert, ConvertFiles)
}

; Returns the full path of the selected row, or "" unless exactly one row is selected.
GetSingleSelectedPath() {
	row := LV1.GetNext(0)
	if (!row || LV1.GetNext(row))
		return ""
	return RTrim(LV1.GetText(row, 1), "\") "\" LV1.GetText(row, 2)
}

; Opens the selected file with its default application.
OpenSelectedFile(*) {
	path := GetSingleSelectedPath()
	if (path = "")
		return
	mainGui.Opt("+OwnDialogs")
	if !FileExist(path) {
		MsgBox("The file no longer exists:`n" path, "Open", "Icon!")
		return
	}
	try {
		Run('"' path '"')
	} catch as err {
		MsgBox("Could not open the file:`n" err.Message, "Open", "Icon!")
	}
}

; Shows the selected file in Windows Explorer.
ShowSelectedInExplorer(*) {
	path := GetSingleSelectedPath()
	if (path = "")
		return
	mainGui.Opt("+OwnDialogs")
	if FileExist(path) {
		Run('explorer.exe /select,"' path '"')
		return
	}
	SplitPath(path, , &dir)
	if DirExist(dir)
		Run('explorer.exe "' dir '"')
	else
		MsgBox("The file and its folder no longer exist:`n" path, "Show in Explorer", "Icon!")
}

SelectAll(select) {
	LV1.Modify(0, select ? "Select" : "-Select")
	UpdateUI()
}


; FFmpeg path selection
; This function allows the user to select the FFmpeg executable file.
BrowseFFmpeg(*) {
	mainGui.Opt("+OwnDialogs")
	if selectedFile := FileSelect(1, edtFFmpeg.Text, "Select FFmpeg", "FFmpeg (ffmpeg.exe)") {
		if IsValidFFmpeg(selectedFile) {
			edtFFmpeg.Text := selectedFile
			SB1.SetText("FFmpeg found: " selectedFile)
		} else {
			MsgBox("The selected file is not a valid ffmpeg.exe.", "Error", "Icon!")
		}
	}
}

OnFFmpegPathChange(*) {
	UpdateCommandPreview()
	ffmpegPath := Trim(edtFFmpeg.Text)
	resolvedPath := ResolveFFmpegPath(ffmpegPath)
	if resolvedPath
		SB1.SetText("FFmpeg found: " resolvedPath)
	else
		SB1.SetText("FFmpeg was not found. Select ffmpeg.exe or use the download button.")
}

; Checks if a path is a valid ffmpeg.exe (file exists and is not a directory)
IsValidFFmpeg(path) {
	attr := FileExist(path)
	return attr != "" && !InStr(attr, "D")
}

; Resolves ffmpeg path: checks if it's a valid file, or searches in PATH
ResolveFFmpegPath(path) {
	if IsValidFFmpeg(path)
		return path
	if (path := FindInPATH("ffmpeg.exe"))
		return path
	return ""
}

; Sets the placeholder text of a single-line Edit control (EM_SETCUEBANNER).
SetEditCue(edit, cueText) {
	DllCall("SendMessageW", "Ptr", edit.Hwnd, "UInt", 0x1501, "Ptr", 1, "Str", cueText, "Ptr")
}

; Builds a file dialog pattern such as "*.mp4;*.mkv" from a space-separated extension list.
ExtPattern(extList) {
	return "*." StrReplace(extList, " ", ";*.")
}

; Returns the version reported by "ffmpeg -version", or "" if it cannot be read.
GetFFmpegVersion(ffmpegPath) {
	logFile := A_Temp "\ffmpeg_ver_" A_TickCount ".log"
	hProc := 0
	pid := 0
	if CreateFFmpegProcess('"' ffmpegPath '" -version', logFile, &hProc, &pid)
		return ""
	if (DllCall("WaitForSingleObject", "Ptr", hProc, "UInt", 3000, "UInt") != 0)
		DllCall("TerminateProcess", "Ptr", hProc, "UInt", 1)
	DllCall("CloseHandle", "Ptr", hProc)
	version := ""
	try {
		text := FileRead(logFile, "UTF-8")
		if RegExMatch(text, "i)ffmpeg version\s+(\S+)", &m)
			version := m[1]
	}
	try FileDelete(logFile)
	return version
}

; Versions with a major number below 5 are reported as old. Git builds are not judged.
IsOldFFmpegVersion(version) {
	static minMajor := 5
	if RegExMatch(version, "i)^n?(\d+)\.", &m)
		return Integer(m[1]) < minMajor
	return false
}

; Searches for an executable in system PATH
FindInPATH(exeName) {
	for dir in StrSplit(EnvGet("PATH"), ";") {
		dir := Trim(dir, ' "')
		if (dir = "")
			continue
		fullPath := RTrim(dir, "\") "\" exeName
		if IsValidFFmpeg(fullPath)
			return fullPath
	}
	return ""
}

; Looks for ffmpeg.exe next to the script, in PATH, and in common install folders.
DetectFFmpeg() {
	candidates := [
		A_ScriptDir "\ffmpeg.exe",
		A_ScriptDir "\ffmpeg\bin\ffmpeg.exe",
		A_ScriptDir "\bin\ffmpeg.exe"
	]
	for path in candidates {
		if IsValidFFmpeg(path)
			return path
	}
	if (path := FindInPATH("ffmpeg.exe"))
		return path
	commonPaths := [
		EnvGet("ProgramFiles") "\FFmpeg\bin\ffmpeg.exe",
		"C:\ffmpeg\bin\ffmpeg.exe",
		EnvGet("LOCALAPPDATA") "\Microsoft\WinGet\Links\ffmpeg.exe",
		EnvGet("ProgramData") "\chocolatey\bin\ffmpeg.exe"
	]
	for path in commonPaths {
		if IsValidFFmpeg(path)
			return path
	}
	return ""
}

; Uses the script folder for settings.ini, or %AppData% when the folder is not writable.
ResolveIniPath() {
	scriptIni := A_ScriptDir "\settings.ini"
	if FileExist(scriptIni) {
		try {
			settingsFile := FileOpen(scriptIni, "a")
			if !settingsFile
				return ResolveAppDataIniPath()
			settingsFile.Close()
		} catch {
			return ResolveAppDataIniPath()
		}
	}
	testFile := A_ScriptDir "\write_test_" A_TickCount ".tmp"
	try {
		FileAppend("x", testFile)
		FileDelete(testFile)
		return scriptIni
	}
	return ResolveAppDataIniPath()
}

ResolveAppDataIniPath() {
	appDataDir := A_AppData "\MediaFileConverter"
	try DirCreate(appDataDir)
	return appDataDir "\settings.ini"
}

; Creates the settings file as UTF-16 so non-ASCII text is stored correctly.
EnsureIniFile() {
	if !FileExist(iniFile)
		FileAppend("[Settings]`n", iniFile, "UTF-16")
}

; Adds a file to the ListView if it is not already present.
AddFileToListView(filePath) {
	global knownFiles
	fullPath := NormalizeFullPath(filePath)
	key := StrLower(fullPath)
	if knownFiles.Has(key)
		return false
	SplitPath(fullPath, &fileName, &dir)
	LV1.Add("", dir, fileName)
	knownFiles[key] := true
	return true
}

NormalizeFullPath(filePath) {
	if !RegExMatch(filePath, "i)^(?:[A-Za-z]:|\\\\)")
		filePath := A_WorkingDir "\" filePath
	return RTrim(StrReplace(filePath, "/", "\"), "\")
}

; Clears the ListView and updates the buttons.
ClearList(*) {
	global knownFiles
	LV1.Delete()
	knownFiles := Map()
	SB1.SetText("You can drag and drop files.")
	UpdateUI()
}

; True when Esc is held down and the foreground window belongs to this script.
EscapePressed() {
	if !GetKeyState("Escape", "P")
		return false
	try {
		return WinGetPID("A") = ProcessExist()
	}
	return false
}

; Collects media files from a folder tree. Returns false when the scan is canceled with Esc.
CollectMediaFiles(folder, files) {
	visited := 0
	Loop Files, RTrim(folder, "\") "\*.*", "R" {
		visited++
		if (Mod(visited, 300) = 0) {
			SB1.SetText("Scanning: " visited " files checked, " files.Length " media files found (press Esc to cancel)...")
			if EscapePressed()
				return false
			Sleep(-1)
		}
		if mediaExts.Has(StrLower(A_LoopFileExt))
			files.Push(A_LoopFileFullPath)
	}
	return true
}

; Shows or hides the marquee progress bar used while files are being scanned and added.
SetScanProgress(show) {
	if show {
		progressScan.Visible := true
		SendMessage(0x40A, 1, 30, progressScan)
	} else {
		SendMessage(0x40A, 0, 0, progressScan)
		progressScan.Visible := false
	}
}

; Adds files or folders to the ListView. Only media files are taken from folders.
AddPaths(paths) {
	global isScanning
	if isScanning
		return
	isScanning := true
	mainGui.Opt("+Disabled")
	SetScanProgress(true)
	try {
		AddPathsCore(paths)
	} finally {
		SetScanProgress(false)
		mainGui.Opt("-Disabled")
		isScanning := false
	}
}

AddPathsCore(paths) {
	files := []
	for path in paths {
		if DirExist(path) {
			if !CollectMediaFiles(path, files) {
				SB1.SetText("Scan canceled. No files were added.")
				return
			}
		} else {
			files.Push(path)
		}
	}

	total := files.Length
	if (total > 2000) {
		SetScanProgress(false)
		answer := MsgBox(total " files were found. Add all of them to the list?", "Add Files", "YesNo Icon?")
		if (answer != "Yes") {
			SB1.SetText("No files were added.")
			return
		}
		SetScanProgress(true)
	}

	duplicateCount := 0
	canceled := false
	LV1.Opt("-Redraw")
	for index, filePath in files {
		if !AddFileToListView(filePath)
			duplicateCount++
		if (Mod(index, 200) = 0) {
			SB1.SetText("Adding files to the list: " index " / " total " (press Esc to stop)...")
			if EscapePressed() {
				canceled := true
				break
			}
			Sleep(-1)
		}
	}
	LV1.Opt("+Redraw")
	SB1Message(duplicateCount)
	if canceled
		SB1.SetText("Adding was stopped. " LV1.GetCount() " files are in the list.")
	UpdateUI()
}

; Adds files to the ListView using a file selection dialog.
AddFiles(*) {
	global lastFilterIndex
	mainGui.Opt("+OwnDialogs")
	videoPattern := ExtPattern(videoExtList)
	audioPattern := ExtPattern(audioExtList)
	imagePattern := ExtPattern(imageExtList)
	filters := [
		[
			"All Media Files",
			videoPattern ";" audioPattern ";" imagePattern
		],
		[
			"Video Files",
			videoPattern
		],
		[
			"Audio Files",
			audioPattern
		],
		[
			"Image Files",
			imagePattern
		],
		[
			"All Files (*.*)",
			"*.*"
		]
	]
	filterIndex := (lastFilterIndex >= 1 && lastFilterIndex <= filters.Length) ? lastFilterIndex : 1
	try {
		result := OpenFileDialog(mainGui, "Select Media Files", filters, "", 0x00081A08, filterIndex)
	} catch as err {
		MsgBox("Could not open the file selection dialog:`n" err.Message, "Error", "Icon!")
		return
	}
	if !IsObject(result)
		return
	lastFilterIndex := result.FilterIndex
	if result.FilePaths.Length
		AddPaths(result.FilePaths)
}

; Adds files to the ListView using drag-and-drop functionality.
DropFiles(gObj, gCtrlObj, FileArray, X, Y) {
	AddPaths(FileArray)
}

; Removes selected files from the ListView.
RemoveSelected(*) {
	global knownFiles
	rows := []
	row := LV1.GetNext(0)
	while row {
		rows.Push(row)
		row := LV1.GetNext(row)
	}
	LV1.Opt("-Redraw")
	Loop rows.Length {
		row := rows[rows.Length - A_Index + 1]
		key := StrLower(NormalizeFullPath(LV1.GetText(row, 1) "\" LV1.GetText(row, 2)))
		if knownFiles.Has(key)
			knownFiles.Delete(key)
		LV1.Delete(row)
	}
	LV1.Opt("+Redraw")
	SB1Message(0)
	UpdateUI()
}

; Starts FFmpeg with stdout/stderr redirected to a log file.
; Returns 0 on success, otherwise a Windows error code.
CreateFFmpegProcess(cmdLine, logFile, &hProcess, &pid) {
	static CREATE_NO_WINDOW := 0x08000000
	hProcess := 0
	pid := 0

	sa := Buffer(3 * A_PtrSize, 0)
	NumPut("UInt", sa.Size, sa, 0)
	NumPut("Int", 1, sa, 2 * A_PtrSize)

	hLog := DllCall("CreateFileW", "Str", logFile, "UInt", 0x40000000, "UInt", 3, "Ptr", sa, "UInt", 2, "UInt", 0x80, "Ptr", 0, "Ptr")
	if (hLog = -1) {
		errorCode := A_LastError
		return errorCode ? errorCode : 1
	}
	hNul := DllCall("CreateFileW", "Str", "NUL", "UInt", 0x80000000, "UInt", 3, "Ptr", sa, "UInt", 3, "UInt", 0x80, "Ptr", 0, "Ptr")
	if (hNul = -1)
		hNul := 0

	siSize := A_PtrSize = 8 ? 104 : 68
	si := Buffer(siSize, 0)
	NumPut("UInt", siSize, si, 0)
	NumPut("UInt", 0x100, si, A_PtrSize = 8 ? 60 : 44)
	stdOffset := A_PtrSize = 8 ? 80 : 56
	NumPut("Ptr", hNul, si, stdOffset)
	NumPut("Ptr", hLog, si, stdOffset + A_PtrSize)
	NumPut("Ptr", hLog, si, stdOffset + 2 * A_PtrSize)

	pi := Buffer(A_PtrSize * 2 + 8, 0)
	wCmd := Buffer(StrPut(cmdLine, "UTF-16") * 2, 0)
	StrPut(cmdLine, wCmd, "UTF-16")

	created := DllCall("CreateProcessW", "Ptr", 0, "Ptr", wCmd, "Ptr", 0, "Ptr", 0, "Int", 1, "UInt", CREATE_NO_WINDOW, "Ptr", 0, "Ptr", 0, "Ptr", si, "Ptr", pi, "Int")
	errorCode := A_LastError
	DllCall("CloseHandle", "Ptr", hLog)
	if hNul
		DllCall("CloseHandle", "Ptr", hNul)
	if !created
		return errorCode ? errorCode : 1

	hProcess := NumGet(pi, 0, "Ptr")
	DllCall("CloseHandle", "Ptr", NumGet(pi, A_PtrSize, "Ptr"))
	pid := NumGet(pi, A_PtrSize * 2, "UInt")
	if hKillJob
		DllCall("AssignProcessToJobObject", "Ptr", hKillJob, "Ptr", hProcess)
	return 0
}

; Close the main GUI and exit the application.
mainGuiClose(*) {
	if convState.active {
		if !ConfirmCancel()
			return true
		if !CancelConversion()
			return true
	}
	ExitApp()
}

; Returns the ListView option that selects a status icon ("" when icons are unavailable).
StatusIcon(name) {
	return statusIcons.Has(name) ? "Icon" statusIcons[name] : ""
}

; Updates the status text, icon and optionally the new file name of a status row.
SetRowStatus(row, status, iconName, outputName?) {
	if IsSet(outputName)
		LV2.Modify(row, StatusIcon(iconName), , status, outputName)
	else
		LV2.Modify(row, StatusIcon(iconName), , status)
}

; Stops the conversion after confirmation.
StopButtonClick(*) {
	if (convState.active && ConfirmCancel())
		CancelConversion()
}

; Suspends or resumes the running FFmpeg process.
TogglePause(*) {
	if (!convState.active || !convState.hProc)
		return
	if convState.paused {
		if (DllCall("ntdll\NtResumeProcess", "Ptr", convState.hProc, "Int") != 0)
			return
		convState.paused := false
		btnPause.Text := "Pause"
		SendMessage(0x410, 1, 0, progressBar)
		SetRowStatus(convState.row, convState.lastStatus, "progress")
		SB2.SetText(convState.inputFile)
	} else {
		if (DllCall("ntdll\NtSuspendProcess", "Ptr", convState.hProc, "Int") != 0)
			return
		convState.paused := true
		btnPause.Text := "Resume"
		SendMessage(0x410, 3, 0, progressBar)
		SetRowStatus(convState.row, "❚❚ Paused - " convState.lastStatus, "wait")
		SB2.SetText("Paused: " convState.inputFile)
	}
}

; Closes the status window; while a conversion runs this asks to stop it first.
statusGuiClose(*) {
	if convState.active {
		if ConfirmCancel()
			CancelConversion()
		return true
	}
	btnOpenFolder.Enabled := false
	LV2.Delete()
	CleanupLogs()
	statusGui.Hide()
	mainGui.Opt("-Disabled")
	mainGui.Show()
	return true
}

; Closes the log window and deletes the per-file FFmpeg logs.
CleanupLogs() {
	global logGui
	if IsObject(logGui) {
		try logGui.Destroy()
		logGui := ""
	}
	for , logFile in rowLogs
		try FileDelete(logFile)
	rowLogs.Clear()
	rowOutputs.Clear()
	btnShowLog.Enabled := false
}

; Shows the FFmpeg log of a row in the status ListView.
ShowLog(row) {
	global logGui
	if (!row || !rowLogs.Has(row))
		return
	try {
		text := FileRead(rowLogs[row], "UTF-8")
	} catch {
		return
	}
	if (StrLen(text) > 200000)
		text := "[...]`n" SubStr(text, -200000)
	text := StrReplace(StrReplace(text, "`r`n", "`n"), "`n", "`r`n")
	if IsObject(logGui)
		try logGui.Destroy()
	logGui := Gui("+Owner" statusGui.Hwnd " +Resize +MinSize400x250", "FFmpeg Log")
	logGui.MarginX := logGui.MarginY := margin
	edtLog := logGui.AddEdit("xm ym w760 h420 ReadOnly -Wrap HScroll VScroll", text)
	logGui.OnEvent("Size", (gObj, MinMax, Width, Height) => edtLog.Move(, , Width - 2 * margin, Height - 2 * margin))
	logGui.OnEvent("Escape", (*) => logGui.Destroy())
	logGui.Show()
	SendMessage(0xB1, StrLen(text), StrLen(text), edtLog)
	SendMessage(0xB7, 0, 0, edtLog)
}

; Shows the log of the selected row, or of the most recent row that has one.
ShowLogButton(*) {
	row := LV2.GetNext(0)
	if (!row || !rowLogs.Has(row)) {
		row := LV2.GetCount()
		while (row > 0 && !rowLogs.Has(row))
			row--
	}
	if row
		ShowLog(row)
}

; Opens the folder of the selected result, or of the last converted file.
OpenOutputFolder(*) {
	row := LV2.GetNext(0)
	if (row && rowOutputs.Has(row)) {
		Run('explorer.exe /select,"' rowOutputs[row] '"')
		return
	}
	if (convState.lastOutputDir != "")
		Run('"' convState.lastOutputDir '"')
}

; The poll timer is paused while the dialog is open so the batch cannot finish underneath it.
ConfirmCancel() {
	SetTimer(PollConversion, 0)
	statusGui.Opt("+OwnDialogs")
	answer := MsgBox("A conversion is in progress. Are you sure you want to cancel?", "Confirm Cancel", "YesNo Icon?")
	if (answer = "Yes" && convState.active)
		return true
	if convState.active
		SetTimer(PollConversion, 150)
	return false
}

; Converts files using FFmpeg based on the selected parameters (asynchronous).
ConvertFiles(*) {
	StartConversion(false)
}

ConvertSelectedFiles(*) {
	StartConversion(true)
}

StartConversion(selectedOnly) {
	global convState
	if convState.active
		return

	mainGui.Opt("+OwnDialogs")
	ffmpegPath := Trim(edtFFmpeg.Text)
	resolvedPath := ResolveFFmpegPath(ffmpegPath)
	if !resolvedPath {
		MsgBox("ffmpeg.exe not found. Please specify a valid FFmpeg path or ensure it's in your system PATH.", "Error", "Icon!")
		return
	}
	if (resolvedPath != ffmpegPath) {
		version := GetFFmpegVersion(resolvedPath)
		question := "The FFmpeg path in the field is not valid.`nUse this FFmpeg instead?`n`n" resolvedPath "`nVersion: " (version != "" ? version : "unknown")
		if IsOldFFmpegVersion(version)
			question .= "`n`nThis version is old and may not support all profiles."
		if (MsgBox(question, "FFmpeg Path", "YesNo Icon?") != "Yes")
			return
		edtFFmpeg.Text := resolvedPath
	}

	ext := Trim(cmbOutputExt.Text)
	if ext = "" {
		MsgBox("Output extension cannot be empty. Please enter an extension (for example, wav).", "Error", "Icon!")
		return
	}
	if !RegExMatch(ext, "^\.")
		ext := "." ext
	if RegExMatch(ext, '[\\/:*?"<>|\s]') {
		MsgBox("Output extension contains invalid characters.", "Error", "Icon!")
		return
	}

	rows := []
	if selectedOnly {
		row := LV1.GetNext(0)
		while row {
			rows.Push(row)
			row := LV1.GetNext(row)
		}
	} else {
		Loop LV1.GetCount()
			rows.Push(A_Index)
	}
	totalFiles := rows.Length
	if totalFiles = 0
		return

	useSameAsSource := optSameAsSource.Value
	outputDir := RTrim(Trim(edtOutputDir.Text), "\")
	if !useSameAsSource {
		if (outputDir = "") {
			MsgBox("Please select an output folder or check 'Same as source'.", "Error", "Icon!")
			return
		}
		if !DirExist(outputDir) {
			try {
				DirCreate(outputDir)
			} catch as err {
				MsgBox("Could not create output folder:`n" err.message, "Error", "Icon!")
				return
			}
		}
	}

	btnStop.Enabled := true
	btnPause.Text := "Pause"
	btnPause.Enabled := true
	btnStatusClose.Enabled := false
	btnOpenFolder.Enabled := false
	LV2.Delete()
	CleanupLogs()
	for rowIndex in rows
		LV2.Add(StatusIcon("wait"), LV1.GetText(rowIndex, 1) "\" LV1.GetText(rowIndex, 2), "Waiting...", "")
	SendMessage(0x410, 1, 0, progressBar)
	progressBar.Value := 0
	progressTxt1.Text := "File 0 of " totalFiles
	progressTxt2.Text := "0%"
	statusGui.Opt("+OwnDialogs")
	statusGui.Opt("+Owner" mainGui.Hwnd)
	statusGui.Show()
	mainGui.Opt("+Disabled")

	convState.active := true
	convState.cancel := false
	convState.paused := false
	convState.index := 0
	convState.total := totalFiles
	convState.converted := 0
	convState.failed := 0
	convState.skipped := 0
	convState.ffmpegPath := resolvedPath
	convState.params := " " Trim(edtFFmpegParams.Text) " "
	convState.ext := ext
	convState.useSameAsSource := useSameAsSource
	convState.outputDir := outputDir
	convState.outputExistPolicy := ddlOutputExist.Text
	convState.pid := 0
	convState.hProc := 0
	convState.row := 0
	convState.rows := rows
	convState.inputFile := ""
	convState.outputFile := ""
	convState.lastOutputDir := ""
	convState.fNameExt := ""
	convState.progressFile := ""
	convState.logFile := ""
	convState.lastStatus := ""
	convState.lastPct := 0
	convState.lastCountText := ""
	convState.duration := 0
	convState.durationTries := 0
	convState.usedOutputs := Map()
	convState.tempOutputFile := ""

	StartNextFile()
}

; Starts the next valid file conversion in the queue.
StartNextFile() {
	global convState
	while (convState.index < convState.total) {
		if convState.cancel {
			FinishConversion(true)
			return
		}

		convState.index++
		idx := convState.index
		rowIndex := convState.rows[idx]

		fileDir := LV1.GetText(rowIndex, 1)
		fileName := LV1.GetText(rowIndex, 2)
		SplitPath(fileName, , , , &fName)

		inputFile := fileDir "\" fileName
		targetDir := convState.useSameAsSource ? fileDir : convState.outputDir
		baseOutputFile := targetDir "\" fName convState.ext

		UpdateProgress(idx, convState.total, 0)

		outputFile := baseOutputFile
		if (convState.outputExistPolicy = "Skip" && FileExist(outputFile)) {
			SetRowStatus(idx, "FILE ALREADY EXISTS", "wait")
			convState.skipped++
			UpdateProgress(idx, convState.total, 100)
			continue
		} else if ((convState.outputExistPolicy = "Auto-rename" && FileExist(outputFile)) || (convState.outputExistPolicy = "Overwrite" && convState.usedOutputs.Has(StrLower(outputFile)))) {
			counter := 1
			while (FileExist(outputFile)) {
				outputFile := targetDir "\" fName " (" counter ")" convState.ext
				counter++
			}
		}

		SB2.SetText(inputFile)
		if !FileExist(inputFile) {
			SetRowStatus(idx, "✖ ERROR: Source file not found", "error")
			convState.failed++
			UpdateProgress(idx, convState.total, 100)
			continue
		}

		if (StrLower(inputFile) = StrLower(outputFile)) {
			SetRowStatus(idx, "✖ ERROR: Input and output file cannot be the same", "error")
			convState.failed++
			UpdateProgress(idx, convState.total, 100)
			continue
		}

		tempOutputFile := targetDir "\" fName ".converting_" A_TickCount convState.ext
		try FileDelete(tempOutputFile)
		convState.tempOutputFile := tempOutputFile
		convState.duration := 0
		convState.durationTries := 0

		progressFile := A_Temp "\ffmpeg_prog_" A_TickCount "_" idx ".txt"
		logFile := A_Temp "\ffmpeg_log_" A_TickCount "_" idx ".log"
		try FileDelete(progressFile)

		cmd := '"' convState.ffmpegPath '" -y -hide_banner -nostdin -nostats -loglevel info -progress "' progressFile '" -i "' inputFile '"' convState.params '"' tempOutputFile '"'
		row := idx
		SetRowStatus(row, "⏳ Converting...", "progress")
		rowLogs[row] := logFile
		btnShowLog.Enabled := true
		LV2.Modify(0, "-Select")
		LV2.Modify(row, "Select Vis")

		try {
			hProc := 0
			pid := 0
			startError := CreateFFmpegProcess(cmd, logFile, &hProc, &pid)
			if startError {
				try FileDelete(progressFile)
				cleanupError := DeleteTemporaryOutput(tempOutputFile)
				errorText := "✖ ERROR: Failed to start FFmpeg (Windows error " startError ")"
				if cleanupError != ""
					errorText .= " (temporary output remains at " tempOutputFile ": " cleanupError ")"
				SetRowStatus(row, errorText, "error")
				convState.failed++
				UpdateProgress(idx, convState.total, 100)
				continue
			}

			convState.pid := pid
			convState.hProc := hProc
			convState.row := row
			convState.inputFile := inputFile
			convState.outputFile := outputFile
			SplitPath(outputFile, &outputFileName)
			convState.fNameExt := outputFileName
			convState.progressFile := progressFile
			convState.logFile := logFile
			convState.lastStatus := "Converting..."
			SetTimer(PollConversion, 150)
			return
		} catch as err {
			try FileDelete(progressFile)
			cleanupError := DeleteTemporaryOutput(tempOutputFile)
			errorText := "✖ ERROR: " err.message
			if cleanupError != ""
				errorText .= " (temporary output remains at " tempOutputFile ": " cleanupError ")"
			SetRowStatus(row, errorText, "error")
			convState.failed++
			UpdateProgress(idx, convState.total, 100)
		}
	}

	FinishConversion(false)
}

; Polls the running FFmpeg process for completion and live progress.
PollConversion() {
	global convState
	if (!convState.active || convState.cancel || !convState.hProc)
		return

	exitCode := 0
	if !DllCall("GetExitCodeProcess", "Ptr", convState.hProc, "UInt*", &exitCode)
		exitCode := 1

	if (exitCode = 259) { ; STILL_ACTIVE
		UpdateLiveProgress()
		return
	}

	SetTimer(PollConversion, 0)
	DllCall("CloseHandle", "Ptr", convState.hProc)
	convState.hProc := 0
	convState.pid := 0
	try FileDelete(convState.progressFile)
	convState.progressFile := ""
	UpdateProgress(convState.index, convState.total, 100)

	if (exitCode = 0 && FileExist(convState.tempOutputFile)) {
		moveSucceeded := false
		try {
			FileMove(convState.tempOutputFile, convState.outputFile, 1)
			moveSucceeded := true
		}
		if (moveSucceeded && FileExist(convState.outputFile)) {
			SetRowStatus(convState.row, "✔ Converted", "ok", convState.fNameExt)
			convState.converted++
			rowOutputs[convState.row] := convState.outputFile
			convState.usedOutputs[StrLower(convState.outputFile)] := true
			SplitPath(convState.outputFile, , &lastOutputDir)
			convState.lastOutputDir := lastOutputDir
		} else {
			savedAs := SaveAlternateOutput(convState.tempOutputFile, convState.outputFile)
			if (savedAs != "") {
				SplitPath(savedAs, &savedName, &savedDir)
				SetRowStatus(convState.row, "✔ Converted (target could not be replaced)", "ok", savedName)
				convState.converted++
				rowOutputs[convState.row] := savedAs
				convState.usedOutputs[StrLower(savedAs)] := true
				convState.lastOutputDir := savedDir
			} else {
				cleanupError := DeleteTemporaryOutput(convState.tempOutputFile)
				errorText := "✖ ERROR: Failed to move output file"
				if cleanupError != ""
					errorText .= " (temporary output remains at " convState.tempOutputFile ": " cleanupError ")"
				SetRowStatus(convState.row, errorText, "error")
				convState.failed++
			}
		}
	} else {
		cleanupError := DeleteTemporaryOutput(convState.tempOutputFile)
		errorMessage := (exitCode != 0)
			? "✖ ERROR: FFmpeg exited with code " exitCode
			: "✖ ERROR: Output file was not created"
		logLine := LastLogLine(convState.logFile)
		if logLine != ""
			errorMessage .= " - " logLine
		if cleanupError != ""
			errorMessage .= " (temporary output remains at " convState.tempOutputFile ": " cleanupError ")"
		SetRowStatus(convState.row, errorMessage, "error")
		convState.failed++
	}
	convState.tempOutputFile := ""

	StartNextFile()
}

; Reads FFmpeg progress file and updates status text with elapsed time and speed.
UpdateLiveProgress() {
	global convState
	if (convState.progressFile = "" || !FileExist(convState.progressFile))
		return

	if (convState.duration <= 0 && convState.durationTries < 80) {
		convState.durationTries++
		convState.duration := ReadLogDuration(convState.logFile)
	}

	try {
		; Only the tail is read; the progress file grows for the whole conversion.
		content := ReadFileTail(convState.progressFile, 1024)
	} catch {
		return
	}

	outTime := ""
	speed := ""
	if RegExMatch(content, "s).*out_time=([^\r\n]+)", &mTime) {
		t := Trim(mTime[1])
		if (t != "" && t != "N/A")
			outTime := t
	}
	if RegExMatch(content, "s).*speed=([^\r\n]+)", &mSpeed) {
		s := Trim(mSpeed[1])
		if (s != "" && s != "N/A")
			speed := s
	}

	if (outTime != "") {
		progressPct := 0
		if (convState.duration > 0) {
			outSec := TimeToSeconds(outTime)
			if (outSec > 0)
				progressPct := Min(100, Round(outSec / convState.duration * 100))
		}

		shortTime := SubStr(outTime, 1, 8)
		statusText := "Converting... (" shortTime (speed != "" ? ", " speed : "") ")"
		if (progressPct > 0)
			statusText .= " — " progressPct "%"

		if (statusText != convState.lastStatus) {
			convState.lastStatus := statusText
			LV2.Modify(convState.row, , , statusText)
			SB2.SetText(convState.inputFile " — " shortTime (speed != "" ? " (" speed ")" : "") (progressPct > 0 ? " [" progressPct "%]" : ""))
		}

		UpdateProgress(convState.index, convState.total, progressPct)
	}
}

; Reads the media duration (seconds) from the "Duration:" line FFmpeg writes to its log.
ReadLogDuration(logFile) {
	try {
		f := FileOpen(logFile, "r", "UTF-8")
		head := f.Read(65536)
		f.Close()
	} catch {
		return 0
	}
	if RegExMatch(head, "Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)", &m)
		return m[1] * 3600 + m[2] * 60 + m[3]
	return 0
}

; Returns the last meaningful line of an FFmpeg log.
LastLogLine(logFile) {
	try {
		tail := ReadFileTail(logFile, 2048)
	} catch {
		return ""
	}
	lines := StrSplit(tail, "`n", "`r")
	Loop lines.Length {
		line := Trim(lines[lines.Length - A_Index + 1])
		if (line != "" && line != "Conversion failed!")
			return SubStr(line, 1, 150)
	}
	return ""
}

; Converts HH:MM:SS time string to seconds
TimeToSeconds(timeStr) {
	parts := StrSplit(timeStr, ":")
	if (parts.Length = 3)
		return parts[1] * 3600 + parts[2] * 60 + parts[3]
	else if (parts.Length = 2)
		return parts[1] * 60 + parts[2]
	else if (parts.Length = 1)
		return parts[1]
	return 0
}

; Reads the last n bytes of a file
ReadFileTail(filePath, maxBytes) {
	f := FileOpen(filePath, "r", "UTF-8")
	fileSize := f.Length
	if (fileSize <= maxBytes) {
		content := f.Read(fileSize)
		f.Close()
		return content
	}

	f.Seek(fileSize - maxBytes)
	content := f.Read(maxBytes)
	f.Close()
	return content
}

; Stops FFmpeg and cleans up partial output.
CancelConversion() {
	global convState
	if !convState.active
		return true
	convState.cancel := true
	SetTimer(PollConversion, 0)

	statusGui.Opt("+OwnDialogs")
	if convState.hProc {
		if !DllCall("TerminateProcess", "Ptr", convState.hProc, "UInt", 1) {
			terminationError := A_LastError
			exitCode := 259
			if !DllCall("GetExitCodeProcess", "Ptr", convState.hProc, "UInt*", &exitCode) || exitCode = 259 {
				convState.cancel := false
				SetTimer(PollConversion, 150)
				MsgBox("Could not stop FFmpeg (Windows error " terminationError ").", "Cancel Error", "Icon!")
				return false
			}
		}
		waitResult := DllCall("WaitForSingleObject", "Ptr", convState.hProc, "UInt", 5000, "UInt")
		if (waitResult != 0) {
			convState.cancel := false
			SetTimer(PollConversion, 150)
			MsgBox("FFmpeg did not stop; the conversion is still running.", "Cancel Error", "Icon!")
			return false
		}
	}
	if (convState.hProc) {
		DllCall("CloseHandle", "Ptr", convState.hProc)
		convState.hProc := 0
	}
	convState.pid := 0

	if (convState.progressFile != "") {
		try FileDelete(convState.progressFile)
		convState.progressFile := ""
	}
	tempOutputFile := convState.tempOutputFile
	cleanupError := DeleteTemporaryOutput(tempOutputFile)
	convState.tempOutputFile := ""
	if (convState.row) {
		if cleanupError != ""
			SetRowStatus(convState.row, "⚠ Canceled; partial output remains", "error")
		else
			SetRowStatus(convState.row, "⚠ Canceled", "error")
	}
	Loop convState.total - convState.index
		SetRowStatus(convState.index + A_Index, "Not started", "wait")
	SendMessage(0x410, 2, 0, progressBar)
	FinishConversion(true)
	if cleanupError != "" {
		SB2.SetText("Could not remove temporary output: " tempOutputFile "`n" cleanupError)
		MsgBox("The partial output could not be removed:`n" tempOutputFile "`n" cleanupError, "Cleanup Warning", "Icon!")
	}
	return true
}

; Moves the finished temporary file to "name (n).ext" when the real target could not be replaced
; (for example a read-only or locked file). Returns the new path, or "" if that failed too.
SaveAlternateOutput(tempFile, outputFile) {
	SplitPath(outputFile, , &dir, &ext, &base)
	suffix := ext != "" ? "." ext : ""
	counter := 1
	candidate := dir "\" base " (" counter ")" suffix
	while FileExist(candidate) {
		counter++
		candidate := dir "\" base " (" counter ")" suffix
	}
	try {
		FileMove(tempFile, candidate)
		return candidate
	}
	return ""
}

DeleteTemporaryOutput(filePath) {
	if (filePath = "" || !FileExist(filePath))
		return ""
	try {
		FileDelete(filePath)
	} catch as err {
		return err.Message
	}
	return FileExist(filePath) ? "The file still exists." : ""
}

; Finalizes the conversion batch and updates the status UI.
FinishConversion(wasCanceled) {
	global convState
	convState.active := false
	convState.cancel := false
	if wasCanceled {
		SB2.SetText("Conversion was canceled by the user.")
	} else {
		SB2.SetText(Format("Process complete. Total files: {1}, Converted: {2}, Failed: {3}, Skipped: {4}", convState.total, convState.converted, convState.failed, convState.skipped))
	}
	convState.paused := false
	btnStop.Enabled := false
	btnPause.Text := "Pause"
	btnPause.Enabled := false
	btnStatusClose.Enabled := true
	btnOpenFolder.Enabled := convState.converted > 0
}

; Saves settings, stops a running FFmpeg process and removes temporary files when the script exits.
CleanupOnExit(*) {
	try SaveSettings()
	if convState.hProc {
		DllCall("TerminateProcess", "Ptr", convState.hProc, "UInt", 1)
		DllCall("WaitForSingleObject", "Ptr", convState.hProc, "UInt", 2000)
	}
	DeleteTemporaryOutput(convState.tempOutputFile)
	if (convState.progressFile != "")
		try FileDelete(convState.progressFile)
	for , logFile in rowLogs
		try FileDelete(logFile)
}

; Updates the status bar message with the number of duplicate files and total file count.
SB1Message(dupeCount) {
	totalFiles := LV1.GetCount()
	if (totalFiles = 0) {
		SB1.SetText("You can drag and drop files.")
		return
	}
	txt := ""
	if dupeCount > 0 {
		txt := dupeCount " files were not added because they are already in the list."
	}
	txt .= " Total file count: " totalFiles
	SB1.SetText(txt)
}

; ListView resizing function
ResizeListView(LV, gWidth, gHeight, r) {
	LV.Move(, , gWidth - 2 * margin, gHeight - r)
	LV.GetPos(, , &w, &h)
	colCount := LV.GetCount("Column")
	colWidths := colCount = 3 ? [
		0.5,
		0.3,
		0.2
	] : [
		0.7,
		0.3
	]
	for i, width in colWidths {
		LV.ModifyCol(i, w * width - 15)
	}
	return h
}

; Main gui resizing
mainGuiSize(gObj, MinMax, Width, Height) {
	if MinMax = -1
		return

	edtCommandPreview.GetPos(&previewX, &previewY)
	edtCommandPreview.Move(previewX, previewY, Width - previewX - margin)

	LV1.GetPos(, &lvY)
	h := ResizeListView(LV1, Width, Height, lvY + 80)

	btnY := lvY + h + margin
	btnAdd.Move(, btnY)
	btnRemove.Move(, btnY)
	btnClearList.Move(, btnY)
	btnConvertSelected.Move(, btnY)
	btnConvertAll.Move(, btnY)

	btnExit.GetPos(, , &w)
	btnExit.Move(Width - w - margin, btnY)
	btnAdd.GetPos(, , , &btnH)
	progressScan.Move(margin, btnY + btnH + 8, Width - 2 * margin)
	WinRedraw(gObj)
}

; Resizes the status window and its components.
statusGuiSize(gObj, MinMax, Width, Height) {
	if MinMax = -1
		return

	h := ResizeListView(LV2, Width, Height, 125)
	textY := margin + h + 8
	progressTxt1.Move(margin, textY)
	progressTxt2.GetPos(, , &w)
	progressTxt2.Move(Width - margin - w, textY)
	progressBar.Move(margin, textY + 20, Width - 2 * margin)
	btnY := textY + 20 + 20 + margin

	buttons := [
		btnStop,
		btnPause,
		btnShowLog,
		btnOpenFolder,
		btnStatusClose
	]
	widths := []
	totalWidth := (buttons.Length - 1) * margin
	for btn in buttons {
		btn.GetPos(, , &btnWidth)
		widths.Push(btnWidth)
		totalWidth += btnWidth
	}
	x := (Width - totalWidth) // 2
	for i, btn in buttons {
		btn.Move(x, btnY)
		x += widths[i] + margin
	}
	WinRedraw(gObj)
}

; Context menu for the ListView
ShowContextMenu(LV, Item, IsRightClick, X, Y) {
	UpdateUI()
	rcMenu.Show(X, Y)
}

; Updates progress bar and text based on current file index and total files.
; fileProgress: optional percentage (0-100) of current file completion
UpdateProgress(index, totalFiles, fileProgress := 0) {
	overallPct := Round((index - 1 + fileProgress / 100) / totalFiles * 100)
	if (overallPct != convState.lastPct) {
		convState.lastPct := overallPct
		progressBar.Value := overallPct
		progressTxt2.Text := overallPct "%"
	}
	countText := "File " index " of " totalFiles
	if (countText != convState.lastCountText) {
		convState.lastCountText := countText
		progressTxt1.Text := countText
	}
}

; Reads an integer from the [Settings] section; missing or invalid values give the fallback.
ReadIniInt(key, fallback) {
	value := IniRead(iniFile, "Settings", key, fallback)
	return IsInteger(value) ? Integer(value) : fallback
}

; Load settings from INI file
LoadSettings(*) {
	global iniFile, customProfileLabel, lastFilterIndex, ffmpegNotice
	lastProfile := ""
	hasSavedParams := false
	hasSavedExt := false
	missingValue := Chr(1)
	savedParams := ""
	savedExt := ""
	ffmpegPath := ""
	mainGui.Opt("+OwnDialogs")
	if FileExist(iniFile) {
		ffmpegPath := IniRead(iniFile, "Settings", "FFMpegPath", "")
		lastProfile := Trim(IniRead(iniFile, "Settings", "LastProfile", ""))
		optSameAsSource.Value := ReadIniInt("SameAsSource", 1) ? 1 : 0
		edtOutputDir.Text := Trim(IniRead(iniFile, "Settings", "OutputDir", ""))
		existPolicy := IniRead(iniFile, "Settings", "OutputExistPolicy", "Skip")
		if (existPolicy = "Skip" || existPolicy = "Overwrite" || existPolicy = "Auto-rename")
			ddlOutputExist.Text := existPolicy
		filterValue := IniRead(iniFile, "Settings", "LastFilterIndex", 1)
		lastFilterIndex := IsInteger(filterValue) ? Integer(filterValue) : 1
		savedParams := IniRead(iniFile, "Settings", "FFmpegParams", missingValue)
		savedExt := IniRead(iniFile, "Settings", "OutputExt", missingValue)
		hasSavedParams := savedParams != missingValue
		hasSavedExt := savedExt != missingValue
		if hasSavedParams
			savedParams := Trim(savedParams)
		if hasSavedExt
			savedExt := Trim(savedExt)
	}

	if !IsValidFFmpeg(ffmpegPath) {
		ffmpegPath := DetectFFmpeg()
		if (ffmpegPath != "") {
			version := GetFFmpegVersion(ffmpegPath)
			ffmpegNotice := "FFmpeg was found automatically:`n" ffmpegPath "`nVersion: " (version != "" ? version : "unknown") "`n`nIf this is not the build you want, change the path in the FFmpeg.exe field."
			if IsOldFFmpegVersion(version)
				ffmpegNotice .= "`n`nThis version is old and may not support all profiles. Consider downloading a newer build."
		}
	}
	edtFFmpeg.Text := ffmpegPath
	if (ffmpegPath = "")
		SB1.SetText("FFmpeg was not found. Select ffmpeg.exe or use the download button.")

	UpdateOutputDirControls()
	LoadProfiles(lastProfile)

	if hasSavedParams
		edtFFmpegParams.Text := savedParams
	if hasSavedExt
		cmbOutputExt.Text := savedExt

	if (lastProfile = customProfileLabel || (lastProfile = "Custom" && !profiles.Has("Custom"))) {
		UpdateProfileDDLDisplay(customProfileLabel)
	} else if profiles.Has(lastProfile) {
		p := profiles[lastProfile]
		if ((hasSavedParams && savedParams != p.params) || (hasSavedExt && savedExt != p.ext))
			UpdateProfileDDLDisplay(customProfileLabel)
	} else if (hasSavedParams || hasSavedExt) {
		UpdateProfileDDLDisplay(customProfileLabel)
	}
	UpdateProfileButtons()
}

; Enable or disable custom output folder controls based on 'Same as source'
UpdateOutputDirControls() {
	useCustom := !optSameAsSource.Value
	edtOutputDir.Enabled := useCustom
	btnBrowseOutputDir.Enabled := useCustom
	UpdateCommandPreview()
}

ToggleSameAsSource(*) {
	UpdateOutputDirControls()
}

BrowseOutputDir(*) {
	mainGui.Opt("+OwnDialogs")
	startDir := DirExist(edtOutputDir.Text) ? edtOutputDir.Text : ""
	if selectedDir := DirSelect(startDir != "" ? "*" startDir : "", 3, "Select Output Folder") {
		edtOutputDir.Text := selectedDir
		UpdateCommandPreview()
	}
}

; Load preset profiles from INI or initialize defaults
LoadProfiles(selectName := "") {
	global iniFile, profiles, profileOrder, defaultProfiles
	profiles := Map()
	profiles.CaseSense := false
	profileOrder := []
	if FileExist(iniFile) {
		sectionText := IniRead(iniFile, "Profiles", , "")
		if (sectionText != "") {
			Loop Parse, sectionText, "`n", "`r" {
				if (A_LoopField = "")
					continue
				eqPos := InStr(A_LoopField, "=")
				if !eqPos
					continue
				pName := Trim(SubStr(A_LoopField, 1, eqPos - 1))
				pVal := SubStr(A_LoopField, eqPos + 1)
				parts := StrSplit(pVal, "|", , 2)
				if (pName != "" && parts.Length >= 1) {
					pExt := Trim(parts[1])
					pParams := parts.Length >= 2 ? Trim(parts[2]) : ""
					if (pExt != "") {
						if !profiles.Has(pName)
							profileOrder.Push(pName)
						profiles[pName] := { ext: pExt, params: pParams }
					}
				}
			}
		}
	}

	migrateDefaults := ReadIniInt("DefaultProfilesVersion", 0) < 2
	if migrateDefaults {
		for profile in defaultProfiles {
			if !profiles.Has(profile.name) {
				profiles[profile.name] := { ext: profile.ext, params: profile.params }
				profileOrder.Push(profile.name)
			}
		}
	}

	orderedNames := Map()
	orderedProfileOrder := []
	for profile in defaultProfiles {
		if profiles.Has(profile.name) {
			orderedProfileOrder.Push(profile.name)
			orderedNames[profile.name] := true
		}
	}
	for name in profileOrder {
		if profiles.Has(name) && !orderedNames.Has(name) {
			orderedProfileOrder.Push(name)
			orderedNames[name] := true
		}
	}
	for name in profiles {
		if !orderedNames.Has(name) {
			orderedProfileOrder.Push(name)
			orderedNames[name] := true
		}
	}
	profileOrder := orderedProfileOrder

	if migrateDefaults {
		try {
			SaveProfiles()
			IniWrite(2, iniFile, "Settings", "DefaultProfilesVersion")
		}
	}

	RefreshProfileDDL(selectName)
}

; Save profiles to INI file
SaveProfiles() {
	global iniFile, profiles, profileOrder
	try {
		EnsureIniFile()
		try IniDelete(iniFile, "Profiles")
		for name in profileOrder {
			if profiles.Has(name) {
				profile := profiles[name]
				IniWrite(profile.ext "|" profile.params, iniFile, "Profiles", name)
			}
		}
	} catch as err {
		MsgBox("Could not save profiles:`n" err.Message, "Error", "Icon!")
	}
}

RemoveProfileFromOrder(name) {
	global profileOrder
	for index, orderedName in profileOrder {
		if (orderedName == name) {
			profileOrder.RemoveAt(index)
			return
		}
	}
}

; Refresh the profile DropDownList and optionally select an item
RefreshProfileDDL(selectName := "", fallbackToCustom := false) {
	global profiles, profileOrder, ddlProfiles, customProfileLabel, defaultProfiles
	names := []
	orderedNames := Map()
	for profile in defaultProfiles {
		name := profile.name
		if profiles.Has(name) {
			names.Push(name)
			orderedNames[name] := true
		}
	}
	for name in profileOrder {
		if profiles.Has(name) && !orderedNames.Has(name) {
			names.Push(name)
			orderedNames[name] := true
		}
	}
	for name in profiles {
		if !orderedNames.Has(name) {
			names.Push(name)
			orderedNames[name] := true
		}
	}
	customProfileLabel := "Custom"
	while profiles.Has(customProfileLabel)
		customProfileLabel .= " (modified)"
	names.Push(customProfileLabel)
	ddlProfiles.Delete()
	if (names.Length > 0) {
		ddlProfiles.Add(names)
		if (selectName = customProfileLabel || profiles.Has(selectName)) {
			ddlProfiles.Text := selectName
		} else if fallbackToCustom {
			ddlProfiles.Text := customProfileLabel
		} else {
			ddlProfiles.Choose(1)
		}
		OnProfileSelect()
	} else {
		UpdateProfileButtons()
	}
}

; Enable or disable Edit/Delete profile buttons based on selection
UpdateProfileButtons() {
	global profiles
	hasSelection := profiles.Has(ddlProfiles.Text)
	btnEditProfile.Enabled := hasSelection
	btnDelProfile.Enabled := hasSelection
}

; Apply selected profile to FFmpeg parameters and output extension fields
OnProfileSelect(*) {
	global profiles, customProfileLabel
	UpdateProfileButtons()
	selectedName := ddlProfiles.Text
	if (selectedName = "" || selectedName = customProfileLabel || !profiles.Has(selectedName))
		return
	p := profiles[selectedName]
	edtFFmpegParams.Text := p.params
	cmbOutputExt.Text := p.ext
	UpdateProfileDDLDisplay(selectedName)
	UpdateCommandPreview()
}

; Switches the DDL to the custom entry unless the fields still match the selected profile.
OnManualParamsChange(*) {
	global profiles, customProfileLabel
	selectedName := ddlProfiles.Text
	if profiles.Has(selectedName) {
		p := profiles[selectedName]
		if (Trim(edtFFmpegParams.Text) == p.params && LTrim(Trim(cmbOutputExt.Text), ".") = p.ext) {
			UpdateCommandPreview()
			return
		}
	}
	UpdateProfileDDLDisplay(customProfileLabel)
	UpdateProfileButtons()
	UpdateCommandPreview()
}

UpdateProfileDDLDisplay(displayName) {
	if (ddlProfiles.Text != displayName)
		ddlProfiles.Text := displayName
}

AddProfile(*) {
	ShowProfileDialog("add")
}

EditProfile(*) {
	selectedName := ddlProfiles.Text
	if (selectedName = "" || !profiles.Has(selectedName))
		return
	ShowProfileDialog("edit", selectedName)
}

DeleteProfile(*) {
	global profiles, profileOrder
	selectedName := ddlProfiles.Text
	if (selectedName = "" || !profiles.Has(selectedName))
		return

	mainGui.Opt("+OwnDialogs")
	if MsgBox("Are you sure you want to delete the profile '" selectedName "'?", "Confirm Delete", "YesNo Icon?") = "Yes" {
		profiles.Delete(selectedName)
		RemoveProfileFromOrder(selectedName)
		SaveProfiles()
		RefreshProfileDDL("", true)
	}
}

; Modal dialog for adding or editing a preset profile
ShowProfileDialog(mode, currentName := "") {
	global profiles, profileOrder
	title := (mode = "add") ? "Add Profile" : "Edit Profile"
	pGui := Gui("+Owner" mainGui.Hwnd " -MinimizeBox -MaximizeBox", title)
	pGui.MarginX := pGui.MarginY := margin

	pGui.AddText("xm ym+3 w115", "Profile &Name:")
	edtName := pGui.AddEdit("x+5 ym w250", mode = "edit" ? currentName : "")

	pGui.AddText("xm y+12 w115", "&Parameters:")
	edtParams := pGui.AddEdit("x+5 yp-3 w250", mode = "edit" ? profiles[currentName].params : edtFFmpegParams.Text)

	pGui.AddText("xm y+12 w115", "&Output Extension:")
	edtExt := pGui.AddEdit("x+5 yp-3 w100", mode = "edit" ? profiles[currentName].ext : cmbOutputExt.Text)

	buttonGroupWidth := 170
	dialogContentWidth := 370
	buttonX := margin + Round((dialogContentWidth - buttonGroupWidth) / 2)
	btnSave := pGui.AddButton("x" buttonX " y+15 w80 Default", "&Save")
	btnCancel := pGui.AddButton("x+10 w80", "&Cancel")

	CloseDialog(*) {
		mainGui.Opt("-Disabled")
		pGui.Destroy()
		mainGui.Show()
	}

	SaveDialog(*) {
		name := Trim(edtName.Text)
		params := Trim(edtParams.Text)
		ext := LTrim(Trim(edtExt.Text), ".")

		pGui.Opt("+OwnDialogs")
		if (name = "") {
			MsgBox("Profile name cannot be empty.", "Error", "Icon!")
			return
		}
		if (ext = "") {
			MsgBox("Output extension cannot be empty.", "Error", "Icon!")
			return
		}
		if (InStr(name, "=")) {
			MsgBox("Profile name cannot contain '='.", "Error", "Icon!")
			return
		}
		if RegExMatch(name, "^[;\[]") {
			MsgBox("Profile name cannot start with ';' or '['.", "Error", "Icon!")
			return
		}
		if RegExMatch(ext, '[\\/:*?"<>|\s]') {
			MsgBox("Output extension contains invalid characters.", "Error", "Icon!")
			return
		}

		if ((mode = "add" || name != currentName) && profiles.Has(name)) {
			if MsgBox("A profile named '" name "' already exists. Overwrite it?", "Confirm", "YesNo Icon?") != "Yes"
				return
		}

		if (mode = "edit" && name != currentName && profiles.Has(currentName)) {
			profiles.Delete(currentName)
			RemoveProfileFromOrder(currentName)
		}

		if !profiles.Has(name)
			profileOrder.Push(name)
		profiles[name] := { ext: ext, params: params }
		SaveProfiles()
		RefreshProfileDDL(name)
		edtFFmpegParams.Text := params
		cmbOutputExt.Text := ext
		UpdateCommandPreview()
		CloseDialog()
	}

	btnSave.OnEvent("Click", SaveDialog)
	btnCancel.OnEvent("Click", CloseDialog)
	pGui.OnEvent("Close", CloseDialog)
	pGui.OnEvent("Escape", CloseDialog)

	mainGui.Opt("+Disabled")
	pGui.Show()
}

; Save settings to INI file
SaveSettings(*) {
	global iniFile, lastFilterIndex
	EnsureIniFile()
	IniWrite(edtFFmpeg.Text, iniFile, "Settings", "FFMpegPath")
	IniWrite(ddlProfiles.Text, iniFile, "Settings", "LastProfile")
	IniWrite(optSameAsSource.Value, iniFile, "Settings", "SameAsSource")
	IniWrite(edtOutputDir.Text, iniFile, "Settings", "OutputDir")
	IniWrite(ddlOutputExist.Text, iniFile, "Settings", "OutputExistPolicy")
	IniWrite(edtFFmpegParams.Text, iniFile, "Settings", "FFmpegParams")
	IniWrite(cmbOutputExt.Text, iniFile, "Settings", "OutputExt")
	IniWrite(lastFilterIndex, iniFile, "Settings", "LastFilterIndex")
}

; Update the UI based on the current state of the ListView and buttons.
UpdateUI(*) {
	global LV1, fileMenu, rcMenu
	UpdateCommandPreview()
	hasSelected := LV1.GetCount("Selected") > 0
	hasItems := LV1.GetCount() > 0
	hasSingle := LV1.GetCount("Selected") = 1

	btnRemove.Enabled := hasSelected
	btnClearList.Enabled := hasItems
	btnConvertSelected.Enabled := hasSelected
	btnConvertAll.Enabled := hasItems

	menuItems := Map(
		menuTxt.open, hasSingle,
		menuTxt.showInExplorer, hasSingle,
		menuTxt.remove, hasSelected,
		menuTxt.clear, hasItems,
		menuTxt.convertSelected, hasSelected,
		menuTxt.convert, hasItems,
		menuTxt.select, hasItems,
		menuTxt.deselect, hasItems,
	)

	for mText, enabled in menuItems {
		for menu in [
			fileMenu,
			rcMenu
		] {
			try {
				enabled ? menu.Enable(mText) : menu.Disable(mText)
			}
		}
	}
}

BuildCommandPreview(params, inputFile, outputFile, overwrite) {
	command := "ffmpeg"
	if overwrite
		command .= " -y"
	command .= ' -i "' inputFile '"'
	if (params != "")
		command .= " " params
	command .= ' "' outputFile '"'
	return command
}

; Shows the command for the first selected file, or the first file in the list.
UpdateCommandPreview(*) {
	SetTimer(RefreshCommandPreview, -120)
}

RefreshCommandPreview() {
	row := LV1.GetNext(0)
	if !row
		row := LV1.GetCount() ? 1 : 0
	if !row {
		edtCommandPreview.Value := ""
		return
	}

	fileDir := LV1.GetText(row, 1)
	fileName := LV1.GetText(row, 2)
	inputFile := fileDir "\" fileName
	SplitPath(fileName, , , , &baseName)
	targetDir := optSameAsSource.Value ? fileDir : RTrim(Trim(edtOutputDir.Text), "\")
	if (targetDir = "")
		targetDir := fileDir
	ext := Trim(cmbOutputExt.Text)
	if (ext != "" && !RegExMatch(ext, "^\."))
		ext := "." ext
	outputFile := targetDir "\" baseName ext
	if (ddlOutputExist.Text = "Auto-rename") {
		counter := 1
		while FileExist(outputFile) {
			outputFile := targetDir "\" baseName " (" counter ")" ext
			counter++
		}
	}

	params := Trim(edtFFmpegParams.Text)
	edtCommandPreview.Value := BuildCommandPreview(params, inputFile, outputFile, ddlOutputExist.Text = "Overwrite")
}

; About dialog
About(*) {
	mainGui.Opt("+OwnDialogs")
	MsgBox(Format("
	(
		{1}
		{2}
		
		©2026
		Mesut Akcan
		makcan@gmail.com
		
		mesutakcan.blogspot.com
		github.com/mesutakcan
		youtube.com/mesutakcan
	)",
		appName, appVer), "About", "Owner" mainGui.Hwnd)
}