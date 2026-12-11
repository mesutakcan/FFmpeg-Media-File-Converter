# FFmpeg Media File Converter

[![AutoHotkey](https://img.shields.io/badge/Language-AutoHotkey_v2-green.svg)](https://www.autohotkey.com/)
[![Platform](https://img.shields.io/badge/Platform-Windows-blue.svg)](https://www.microsoft.com/windows)
[![GitHub release](https://img.shields.io/github/v/release/mesutakcan/FFmpeg-Media-File-Converter)](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/releases)
[![GitHub downloads](https://img.shields.io/github/downloads/mesutakcan/FFmpeg-Media-File-Converter/total)](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/releases)
[![License](https://img.shields.io/github/license/mesutakcan/FFmpeg-Media-File-Converter)](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/blob/main/LICENSE)
[![GitHub issues](https://img.shields.io/github/issues/mesutakcan/FFmpeg-Media-File-Converter)](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/issues)
[![GitHub stars](https://img.shields.io/github/stars/mesutakcan/FFmpeg-Media-File-Converter?style=social)](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/stargazers)
[![GitHub forks](https://img.shields.io/github/forks/mesutakcan/FFmpeg-Media-File-Converter?style=social)](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/forks)

FFmpeg Media File Converter is an open-source desktop application developed with AutoHotkey v2.0. It provides a graphical interface for batch-converting video, audio, and image files using FFmpeg, with customizable presets, live progress monitoring, process control, and per-file logging.

![Main Interface Screenshot](docs/ss-1.png)
![Conversion Status Screenshot](docs/ss-2.png)

## Features

- **Automatic FFmpeg Detection**: Automatically looks for `ffmpeg.exe` next to the application (`ffmpeg.exe`, `ffmpeg\bin\ffmpeg.exe`, `bin\ffmpeg.exe`), in the system `PATH`, and in common installation folders (Program Files, `C:\ffmpeg`, WinGet, Chocolatey). Checks the FFmpeg version and warns when a build older than v5 is detected.
- **Settings Persistence**: Automatically saves your FFmpeg path, selected profile, parameters, output extension, output folder options, collision policy, and last file filter index to `settings.ini` on exit (falling back to `%AppData%\MediaFileConverter\settings.ini` if the application folder is not writable).
- **Drag-and-Drop & Command-Line Support**: Add files or folders by dragging and dropping them onto the main window, or by passing paths as command-line arguments (relative paths are resolved from the working directory).
- **Recursive Media Folder Scanning**: Adding folders recursively scans subfolders for supported video, audio, and image files with a progress indicator, duplicate detection, confirmation for batches over 2,000 files, and `Esc` cancellation when the window is active.
- **Media File Filters & Reusable Open Dialog**: The file picker groups formats into *All Media Files*, *Video Files*, *Audio Files*, *Image Files*, and *All Files*, remembering the last filter used. Implemented with [OpenFileDialog.ahk](./src/OpenFileDialog.ahk), which can also be reused in other AutoHotkey v2 projects.
- **File List Management & Quick Actions**: Add, remove, clear, select all, or deselect files. Right-clicking or using the **File** menu lets you open a single selected file with its default application (**Open**) or reveal it in Windows Explorer (**Show in Explorer**). Menu and button states update dynamically based on the list and selection.
- **Built-in & Custom Profiles**: Includes preset profiles for images (`JPEG`, `PNG`, `WebP`), audio (`WAV`, `MP3`, `AAC`, `FLAC`, `OPUS`), video (`MP4 (H.264 + AAC)`), and audio extraction (`Extract Audio (Copy)`). You can **Add**, **Edit**, and **Delete** profiles, or switch to **Custom** automatically when editing parameters or extensions manually.
- **Customizable Parameters & Output Extension**: Enter custom FFmpeg parameters (or leave them blank to let FFmpeg choose a codec for the target extension) and pick or type any output extension.
- **Output Folder & Collision Policies**: Write outputs to the same folder as each source file (**Same as source**) or to a custom output folder (created automatically if missing). Choose how existing target files are handled: **Skip**, **Overwrite**, or **Auto-rename** (`name (1).ext`, etc.).
- **Command Preview**: Inspect the read-only FFmpeg command line for the currently selected file (or the first file in the list) before starting conversion.
- **Selected or Batch Conversion**: Convert only the highlighted rows (**Convert selected**) or process the entire queue (**Convert all**).
- **Conversion Status & Live Progress**: Dedicated resizable **Conversion Status** window displaying per-file status with in-memory anti-aliased GDI+ status icons ([StatusIcons.ahk](./src/StatusIcons.ahk)), elapsed time, conversion speed, duration-based percentage (parsed from FFmpeg's `Duration:` log line and `-progress` output), and overall batch progress.
- **Pause, Resume & Safe Cancellation**: Pause and resume the active FFmpeg process (`Pause` / `Resume`), or cancel the batch immediately (`Stop` or closing the status window) with automatic cleanup of temporary outputs. A Windows Job Object ensures `ffmpeg.exe` is also terminated if the application closes unexpectedly.
- **Safe Temporary File Handling**: Conversions write to a temporary `*.converting_<tick><ext>` file first and move it to the final destination only after FFmpeg succeeds. If an overwrite target cannot be replaced (e.g., locked or read-only) or a batch contains duplicate output names, an alternate numbered filename is saved instead of losing data.
- **Per-File FFmpeg Log Viewer**: Inspect the FFmpeg output log for any row via **Show Log** or by double-clicking a row in the **Conversion Status** list.
- **Open Output Folder**: Open the output folder—or highlight the selected converted file in Windows Explorer—directly from the **Conversion Status** window.
- **Resizable Interface & Help Links**: Both the main and status windows are resizable, with quick access to FFmpeg downloads, general documentation, and formats documentation.

## Project Structure

- [src/MediaFileConverter.ahk](./src/MediaFileConverter.ahk) — Main application script (GUI, conversion queue, settings, and profile management).
- [src/OpenFileDialog.ahk](./src/OpenFileDialog.ahk) — Multi-select Windows Open File dialog wrapper with custom filters.
- [src/StatusIcons.ahk](./src/StatusIcons.ahk) — GDI+ status icon generator for the conversion status ListView.

## Requirements

- **FFmpeg**: Ensure FFmpeg is installed on your system (FFmpeg v5 or newer is recommended). You can download it from [FFmpeg.org](https://ffmpeg.org/). If `ffmpeg.exe` is in the application folder, in your system `PATH`, or in a standard install location, it will be detected automatically.
- **AutoHotkey v2.0**: Required only if you want to run or modify [MediaFileConverter.ahk](./src/MediaFileConverter.ahk) directly from source. Download it from [AutoHotkey.com](https://www.autohotkey.com/).  
  Note: AutoHotkey installation is not required to run a compiled `MediaFileConverter.exe`.

## Installation

1. Download `MediaFileConverter.exe` from the [GitHub Releases](./releases) page.
2. Ensure FFmpeg is installed (either in your `PATH`, next to the executable, or in a known folder such as `C:\ffmpeg\bin\ffmpeg.exe`).
3. Launch `MediaFileConverter.exe`.

To run from source instead, open [src/MediaFileConverter.ahk](./src/MediaFileConverter.ahk) with AutoHotkey v2.0.

## Usage

1. Launch the application (`MediaFileConverter.exe` downloaded from Releases, or `src/MediaFileConverter.ahk` when running from source).
2. Add files or folders by dragging and dropping them onto the window, passing paths on the command line, or clicking **Add files**.
3. Verify the `FFmpeg.exe` path (auto-detected on startup if available, or select it with `...`).
4. Choose a **Profile** or customize **Parameters** and **Output Extension** (leave parameters blank to let FFmpeg select a codec based on the output extension).
5. Select whether to save in **Same as source** or a custom **Output Folder**, choose an **If output exists** policy (**Skip**, **Overwrite**, or **Auto-rename**), and verify the **Command Preview**.
6. Click **Convert selected** or **Convert all** to begin.
7. Monitor progress in the **Conversion Status** window: use **Pause**/**Resume** or **Stop** as needed, click **Show Log** (or double-click a row) to inspect FFmpeg output, and click **Open Folder** after conversions complete.

## License

See the [LICENSE](LICENSE) file for license details.

## Author

- **Mesut Akcan**  
  - [GitHub](https://github.com/mesutakcan)  
  - [YouTube](https://youtube.com/mesutakcan)  
  - [Blog](https://mesutakcan.blogspot.com)  

## Contributing

Contributions are welcome! To contribute:
1. Fork the repository.
2. Create a new branch for your feature or bug fix.
3. Commit your changes and push them to your fork.
4. Open a pull request with a detailed description of your changes.
