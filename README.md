![Cedarflake Ame](docs/images/ame.png)

<p align="center">English | <a href="./README.zh-Hans.md">简体中文</a> | <a href="./README.ja.md">日本語</a></p>

Ame is a local-first Windows photo library for everyday use, with image browsing, intelligent
search, automatic classification, and duplicate cleanup. It works with existing image folders and
supports timeline browsing, favorites, albums, and file management.
It is free and open source under [Apache-2.0](LICENSE).

![Ame gallery, image viewer, search, albums, duplicate groups, and file organization](docs/images/ame-showcase.webp)

## Download

Ame is available for **Windows 11 x64 and ARM64**. Choose a version below:

| Version | Installation and updates |
| --- | --- |
| <a href="https://apps.microsoft.com/detail/9NRXBZ70WGVX"><img src="https://get.microsoft.com/images/en-us%20dark.svg" alt="Download from the Microsoft Store" width="200"></a> | Install and update through Microsoft Store. |
| **[MSI installer](https://github.com/Cedarflake/Cedarflake-Ame/releases)** | Includes image-analysis models, the runtime, and a background library-update service. Installation requires administrator permissions. Supports in-app updates. |
| **[Portable ZIP](https://github.com/Cedarflake/Cedarflake-Ame/releases)** | Extract and run without installation. Enable analysis features in Settings to download their models. Supports in-app updates. |

Choose `x64` for Intel or AMD PCs and `arm64` for Windows on Arm PCs.
Switching from an installed x64 MSI to ARM64 requires uninstalling the x64 version first.

Packages from GitHub Releases are unsigned. See the [release notes](docs/releases/README.md)
for changes and known limits.

## Features

### Browse your library and revisit past years

Bring folders from different drives into a photo wall or a square grid. Sort by capture, creation
or modification date, or by filename. Jump to a date on the timeline. Ame tracks new, changed,
moved and deleted files and catches up at the next launch if you made changes while it was closed.

**On this day** brings together photos taken on today's date in previous years. Browse by year,
watch a slideshow, or exclude screenshots, folders and individual photos.

### Find pictures and read text in them

Search by filename, path, a reference image or a description such as “sunset by the sea”.
Narrow the search to a folder or album and filter by format, date, dimensions, file size or camera.

To find a screenshot, search for words you remember seeing in it. Open the image to see matches
highlighted, then select and copy any part of the text, down to a single character.

### Albums and favorites

- **Favorites and albums** let you handpick photos, choose album icons and move photos between albums.
- **Rule albums** save searches and filters, including descriptions and camera filters. Open an
  album to see which photos match now.
- **Smart albums** use SigLIP 2 to classify images on your PC. Change icons, edit category names
  and descriptions, or add your own terms. Reset one built-in term or all of them while keeping
  your custom terms and enabled categories.
- **People** groups photos by face on your device. Add names and select a portrait to see photos
  of that person.
- **Places** shows geotagged photos on an offline map. Select a pin or a place in the list to see
  the photos. Return to the map at the same position and zoom level.

### Organize photos and check image quality

In **Organize**, review exact duplicates and visually similar photos separately. Adjust how closely
images need to match and compare files and locations. In the gallery, collapse identical copies
or filter the photo wall to show only duplicate or similar groups.

Clean up one group, selected groups or the entire list. Keep the preferred copy of an exact
duplicate or the photos you select in a similar group. If you make no selection, Ame keeps the
group's representative. **Photo quality** flags possible blur, overexposure, underexposure and
low resolution, and explains which photos it recommends keeping in similar groups.

Use organization mode to review photos one at a time. Defer an image or mark it as
**No action needed**. Undo and redo decisions, and pick up where you left off.

### Manage files and metadata

- Copy, move, rename, recycle or permanently delete files in batches. Check conflicts, skipped
  files and failures in the operation history and resume supported interrupted operations.
- File photos under `destination/album name/year` or build folders from dates, source folders,
  albums, categories and custom text. Rename files with numbers or letters in sequence.
  Preview the results and save templates for reuse.
- Correct capture times, edit details such as the author, or remove private metadata such as
  location and camera details. For JPEG and still PNG files up to 64 MiB each, Ame saves a copy
  by default. You can choose to edit the original instead.

### View and compare images

Open a picture from File Explorer and browse nearby images in its folder. Zoom, fit to the window,
view at actual size, rotate, go full screen or compare two photos side by side. Use the thumbnail
strip to switch images and return to the same spot in the gallery.

Inspect dimensions, format, file size, path, camera details and dates, or copy the displayed image
to the clipboard.

### Features and data settings

The Microsoft Store and MSI editions include the models and enable all eight analysis features
by default. The portable edition starts with duplicate and similarity checks and downloads
models on request. Choose which features run in **Settings → Features**. Ame remembers your
choices across updates. For smart albums, let Ame select a GPU, choose one yourself,
or use the CPU.

Manage analysis results, thumbnails and the library database in **Settings → Data**.

Ame uses Material 3 with light, dark and system themes and the Windows accent color. The interface
is available in English, Simplified Chinese and Japanese, with keyboard shortcuts and local
diagnostic exports.

## Run from source

To build Ame, use Windows 11 x64, the Flutter SDK pinned in [`.fvmrc`](.fvmrc),
the Rust toolchain in [rust-toolchain.toml](rust-toolchain.toml), and Visual Studio 2022 with
the **Desktop development with C++** workload, Windows SDK, and CMake tools.
For Windows on Arm, see the [ARM64 build instructions](docs/acceptance/quality/commands.md#build-on-windows-arm64).

Install [FVM](https://fvm.app/documentation/getting-started/installation) and run these commands
from the repository root. After setup, only the last command is needed to start Ame.

```powershell
fvm use
fvm flutter pub get --enforce-lockfile
fvm flutter run -d windows
```

The interface is built with Flutter and Material 3. Rust handles the catalog, file tracking,
previews, image analysis, and file operations, with SQLite storing the library.

For more detail, see the [roadmap](docs/roadmap.md),
[development guide](docs/development/repository-layout.md),
[build and test commands](docs/acceptance/quality-gates.md), or the
[architecture notes](docs/architecture/README.md).

## Acknowledgements

Thanks to OpenAI for supporting the development and maintenance of Ame through the
[Codex for Open Source](https://developers.openai.com/community/codex-for-oss) program.

## License

Copyright 2026 Cedarflake Ame contributors.

Except where otherwise noted, Cedarflake Ame is licensed under the
[Apache License, Version 2.0](LICENSE) (`Apache-2.0`).
Third-party code, dependencies, model weights, and resources retain their own licenses and notices.

The logo, app icons and wordmark belong to their respective rights holders.
You may use them, the [listed screenshots](docs/images/README.md)
and your own captures in reviews, tutorials and project showcases, including
critical coverage. See the [display terms](EULA.md#third-party-display).
Advertising another product requires separate permission.

End-user terms are described in [EULA.md](EULA.md).
Information handling is described in the [Privacy Statement](PRIVACY.md).
