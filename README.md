# DownloadShelf

A small panel pinned to the bottom-right corner of the screen that lists `~/Downloads`, newest first,
so you can drag a file straight into a browser upload, Slack, Mail and so on. It floats above every
window, on every desktop Space, including full-screen apps. No Dock icon.

## Build and run

```bash
./build.sh && open build/DownloadShelf.app
```

The build runs a quick self-test of the file listing first. If macOS asks, allow access to the Downloads folder.

## Use

- **Drag** any row out of the panel to drop that file somewhere.
- **⊖** hides the panel into a small round button in the corner; click the button to bring the list back.
- **⊗** quits.
- The list updates by itself when files are added, removed or renamed.

To start it at login: System Settings › General › Login Items › **+** › pick `build/DownloadShelf.app`.
