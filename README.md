# FFmpeg Media File Converter

FFmpeg Media File Converter is an open-source application developed with AutoHotkey v2.0. It provides an intuitive graphical interface for converting media files using FFmpeg. Users can easily select files, customize FFmpeg parameters, and monitor the conversion process.

![Main Interface Screenshot](docs/ss-1.png)
![Conversion Status Screenshot](docs/ss-2.png)

## Features

- **Settings Persistence**: User settings (FFmpeg path, parameters, output extension) are saved to an INI file and automatically loaded on startup.
- **"Save settings on Exit" Option**: Control whether settings are saved on exit with a simple checkbox.
- **Drag-and-Drop Support**: Quickly add files by simply dragging and dropping them into the application.
- **Resizable Interface**: Resize the application window to suit your preferences.
- **File List Management**: Add, remove, or clear files from the conversion list.
- **Customizable FFmpeg Parameters**: Specify FFmpeg parameters for advanced control over the conversion process.
- **Output Format Selection**: Choose the desired output file extension. An extension is required before conversion can start.
- **Conversion Progress Monitoring**: View the status of each file and overall progress in a dedicated status window.
- **Cancel Ongoing Conversions**: Request cancellation; the current file finishes before the remaining files are skipped.
- **Command Line Parameters**: Add files for conversion by passing them as command line arguments when launching the application.
- **Dynamic Menu System**: Menu and context menu items are dynamically enabled/disabled based on the file list and selection state.
- **Download & Help Buttons**: Access FFmpeg downloads and documentation directly from the application.
- **Improved Error Handling**: User-friendly error messages and checks (e.g., for FFmpeg path validity).

## What's New in v1.2

- FFmpeg selects a codec based on the output format when the parameters field is blank, avoiding a forced PCM codec for formats such as MP3.
- Older saved `-acodec pcm_s16le` defaults are automatically treated as blank parameters.
- Conversion now validates the output extension and reports FFmpeg failures and missing output files.
- Cancellation requests stop the batch after the current file finishes. Closing the status window during conversion also requests cancellation.
- Relative file names passed on the command line are resolved from the working directory.
- Removed global keyboard shortcuts that interfered with editing text fields.

## What's New in v1.1

- Settings are now saved to and loaded from an INI file.
- Added "Save settings on Exit" checkbox.
- Menu and context menu items are dynamically enabled/disabled.
- Unified UI update function for buttons and menus.
- Added buttons and menu items for FFmpeg download and help.
- Improved drag & drop and command line file adding.
- Enhanced status window and resizing.
- Improved error handling and user feedback.
- Code refactored for better modularity and readability.

## Requirements

- **FFmpeg**: Ensure FFmpeg is installed on your system. You can download it from [FFmpeg.org](https://ffmpeg.org/). After downloading, extract the files and note the path to `ffmpeg.exe`.
- **AutoHotkey v2.0**: To review and run the source code [MediaFileConverter.ahk](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/blob/main/src/MediaFileConverter.ahk), AutoHotkey v2.0 must be installed. Download it from [AutoHotkey.com](https://www.autohotkey.com/).  
  Note: AutoHotkey installation is not required to run the `MediaFileConverter.exe` file.

## Installation

1. Download `MediaFileConverter.exe` file
2. Ensure FFmpeg is installed and note its file path (e.g., `C:\Program Files\FFmpeg\bin\ffmpeg.exe`).
3. Place the `MediaFileConverter.exe` file in a convenient location and double-click to run it.

## Usage

- Launch the application by running the `MediaFileConverter.exe` file.
- Drag and drop media files into the application or use the "Add File" button to select files.
- Specify the FFmpeg executable path if it is not already set.
- Set a non-empty output file extension. Leave FFmpeg parameters blank to let FFmpeg select a codec based on the output format. For explicit Opus-to-MP3 encoding, use `-c:a libmp3lame -q:a 2`.
- Click the "Convert" button to start the conversion process.
- Monitor the progress in the status window. Cancellation takes effect after the currently running file finishes.

## License

This project is licensed under the [GNU Affero General Public License (AGPL)](https://github.com/mesutakcan/FFmpeg-Media-File-Converter/blob/main/LICENSE).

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
