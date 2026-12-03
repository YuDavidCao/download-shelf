# DownloadShelf

A small panel pinned to the bottom-right corner of the screen that lists `~/Downloads`, newest first,
so you can drag a file straight into a browser upload, Slack, Mail and so on. It floats above every
window, on every desktop Space, including full-screen apps. No Dock icon.

## Build and run

Needs macOS 26 or later.

```bash
./build.sh && open build/DownloadShelf.app
```

The build runs a quick self-test of the file listing first. If macOS asks, allow access to the Downloads folder.

## Use

- **Drag** any row out of the panel to drop that file somewhere. ⌘-click or ⇧-click to select several rows, then drag any selected row to drop them all.
- **Search** filters the list by file name.
- **Move it**: drag the title bar, or drag the round button when it's hidden. It reopens where you left it, hidden or not; the first launch puts it in the bottom-right corner.
- **⊖** hides the panel into a small round button; click the button to bring the list back. It shrinks and grows toward the screen corner it's nearest, so it stays where you put it.
- **⋯** › **Start at Login** opens it automatically when you log in. **⋯** › **Quit** quits.
- The list updates by itself when files are added, removed or renamed.
