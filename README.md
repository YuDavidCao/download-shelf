# DownloadShelf

A small panel pinned to the bottom-right corner of the screen that lists `~/Downloads`, newest first,
so you can drag a file straight into a browser upload, Slack, Mail and so on. It floats above every
window, on every desktop Space, including full-screen apps, and hides in Mission Control. No Dock icon.

<p>
  <img src="docs/panel.png" width="346" alt="The DownloadShelf panel: a Downloads title with hide and more buttons, a search field, and a list of files with their icons">
  &nbsp;&nbsp;
  <img src="docs/hidden.png" width="94" alt="The panel hidden as a small round button with a download arrow">
</p>

## Install

Needs macOS 26 or later.

Download `DownloadShelf-<version>.zip` from [Releases](../../releases), unzip it, and move `DownloadShelf.app` to
Applications. The app isn't notarized, so the first time you open it macOS will block it: go to
System Settings › Privacy & Security, scroll down, and click **Open Anyway**.

## Build from source

```bash
./build.sh && open build/DownloadShelf.app
```

The build runs a quick self-test of the file listing first. If macOS asks, allow access to the Downloads folder.

## Use

- **Drag** any row out of the panel to drop that file somewhere. ⌘-click or ⇧-click to select several rows, then drag any selected row to drop them all.
- **Click** a row to select it, **double-click** to open it, like in Finder.
- **Search** filters the list by file name.
- **Move it**: drag the title bar, or drag the round button when it's hidden. It reopens where you left it, hidden or not; the first launch puts it in the bottom-right corner.
- **⊖** hides the panel into a small round button; click the button to bring the list back. It shrinks and grows toward the screen corner it's nearest, so it stays where you put it.
- **⋯** › **Start at Login** opens it automatically when you log in. **⋯** › **Quit** quits.
- The list updates by itself when files are added, removed or renamed.

To show a different folder, launch it with `DOWNLOADSHELF_DIR` set:
`open --env DOWNLOADSHELF_DIR=/path/to/folder build/DownloadShelf.app`.

## License

[MIT](LICENSE)
