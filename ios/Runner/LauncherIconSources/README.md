# Launcher icons

The current icon (2026-12-25) is a blue car seen from above between two yellow
bay lines on a cream plate. The default icon has no lettering; the eleven floor
icons F1–F5/B1–B6 write the floor on the car's roof. See "주차 칸 아이콘 ·
2026-12-25" in `DESIGN.md`.

Regenerate and check from the repository root:

```sh
PLAYWRIGHT_DIR=/path/to/playwright node assets/launcher/generate.cjs
python3 ios/Runner/LauncherIconSources/check.py
```

`generate.cjs` renders and validates everything first, then writes the iPhone and
iPad sets, the Android legacy, adaptive foreground and monochrome layers, the web
icons, the in-app mark, the SVG sources and `assets/launcher/manifest.json`. The
SVGs name Noto Sans KR without embedding it, so view the PNGs for the final look.
The adaptive icon XML is maintained by hand.

`check.py` needs only Python. It compares every icon with the SHA-256 in the
manifest, rejects unlisted icons, and tests catalog sizes, opaque iOS RGB, and the
roof, windscreen and floor label of the Android layers.

The files here belong to earlier designs. `generate.cjs` in this folder draws the
old pin and stops unless given `--legacy-pin`, which overwrites the current icons.
The eight colour sets (`AppIconBlack` … `AppIconWhite`) remain for compatibility
only; the current generator does not touch them.

Xcode's `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` is configured in all three
Runner configurations. Xcode generates `CFBundleIcons` and iPad entries; those
keys are deliberately not maintained manually in Info.plist.

The app applies the icon for the server-confirmed parking floor when active.
Logging out, having no parking record or using an unsupported floor restores
the default icon. No manual color picker is shown. iOS may display its system
icon-change notice; changes made by family members are applied on the next
app activation. See `docs/DECISIONS.md` for the current behavior contract.

References checked 2026-11-02:

- [Apple alternate icon configuration](https://developer.apple.com/documentation/xcode/configuring-your-app-to-use-alternate-app-icons)
- [Apple setAlternateIconName](https://developer.apple.com/documentation/uikit/uiapplication/setalternateiconname(_:completionhandler:))

Local validation covers the bridge and complete RGB asset catalog.
Xcode compilation and actual SpringBoard icon changes must also be validated on
macOS/iOS; local Linux tests do not prove those system behaviors.
