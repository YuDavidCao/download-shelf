# DownloadShelf

A small panel pinned to the bottom-right corner of the screen that lists `~/Downloads`, newest first,
so you can drag a file straight into a browser upload, Slack, Mail and so on. It floats above every
window, on every desktop Space, including full-screen apps. No Dock icon.

## Build and run

Needs macOS 15 or later.

```bash
./build.sh && open build/DownloadShelf.app
```

The build runs a quick self-test of the file listing first. If macOS asks, allow access to the Downloads folder.

## Use

- **Drag** any row out of the panel to drop that file somewhere.
- **Move it**: drag the title bar, or drag the round button when it's hidden. It starts in the bottom-right corner on each launch.
- **⊖** hides the panel into a small round button; click the button to bring the list back. It shrinks and grows toward the screen corner it's nearest, so it stays where you put it.
- **⊗** quits.
- The list updates by itself when files are added, removed or renamed.

To start it at login: System Settings › General › Login Items › **+** › pick `build/DownloadShelf.app`.
