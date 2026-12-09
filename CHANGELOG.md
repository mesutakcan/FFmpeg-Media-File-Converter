## CHANGELOG

### v1.0 (04/05/2025)

- First version

### v1.1 (14/06/2025)

- Settings are now saved to and loaded from an INI file.
- Added "Save settings on Exit" checkbox.
- Menu and context menu items are dynamically enabled/disabled.
- Unified UI update function for buttons and menus.
- Added buttons and menu items for FFmpeg download and help.
- Improved drag & drop and command line file adding.
- Enhanced status window and resizing.
- Improved error handling and user feedback.
- Code refactored for better modularity and readability.

### v1.2 (04/12/2026)

- FFmpeg selects a codec based on the output format when the parameters field is blank, avoiding a forced PCM codec for formats such as MP3.
- Older saved `-acodec pcm_s16le` defaults are automatically treated as blank parameters.
- Conversion now validates the output extension and reports FFmpeg failures and missing output files.
- Cancellation requests stop the batch after the current file finishes. Closing the status window during conversion also requests cancellation.
- Relative file names passed on the command line are resolved from the working directory.
- Removed global keyboard shortcuts that interfered with editing text fields.

### v2.0 (09/12/2026)

- Added separate **Convert selected** and **Convert all** actions.
- Added **Pause / Resume** support for the active FFmpeg process and immediate **Stop** cancellation with temporary file cleanup.
- Added a per-file **FFmpeg Log** viewer (**Show Log** button and double-clicking a row in the **Conversion Status** window).
- Added in-memory GDI+ status icons ([StatusIcons.ahk](./src/StatusIcons.ahk)) for waiting, in-progress, completed, and error states.
- Added preset conversion profiles for images, audio, and video along with **Add**, **Edit**, and **Delete** profile management.
- Added **Output Folder** selection (**Same as source** or custom directory) and output collision policies (**Skip**, **Overwrite**, and **Auto-rename**), plus a **Command Preview** box.
- Added duration-based percentage and FFmpeg speed reporting parsed from FFmpeg's log and `-progress` output.
- Outputs are written to temporary files and moved into place only after a successful conversion; failed or canceled temporary outputs are cleaned up, and a Windows Job Object prevents orphaned FFmpeg processes.
- Added automatic FFmpeg detection (application folder, system `PATH`, and common install directories) with version checking for older builds (`< v5`).
- Added recursive media folder scanning with `Esc` cancellation and confirmation for large batches (`> 2,000` files), plus **Open** and **Show in Explorer** menu actions.
- Settings are saved automatically on exit (with `%AppData%\MediaFileConverter\settings.ini` fallback when the script folder is not writable); the save-on-exit checkbox was removed.
