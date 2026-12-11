# Retained upstream code

This document records retained KDE-derived implementations and maintenance guidance. See [ATTRIBUTION.md](../ATTRIBUTION.md) for other code, historical provenance and asset licenses.

Rule: keep KDE's backend and infrastructure as upstream has it, and limit
our changes to presentation and the behaviour Windows needs. Upstream code
is never merged automatically: read the upstream diff, then port by hand.

## Components

| Component | Upstream source | Based on | Plasma it needs |
|---|---|---|---|
| System tray (`plasma/applets/org.kde.windowsmodern.systemtray`) | plasma-workspace `applets/systemtray` | 6.7.0 (July 2026), ported to 6.8 | 6.7 |
| Taskbar, Icon Tasks (`plasma/applets/org.kde.windowsmodern.icontasks`) | plasma-desktop `applets/taskmanager` | 6.7 (July 2026); C++ backend synced to 6.8.0 | 6.7, KDE Frameworks 6.26 |
| Digital clock (`plasma/applets/org.kde.windowsmodern.digitalclock`) | plasma-workspace `applets/digital-clock` | 6.7 (July 2026) | 6.6 |
| Show desktop (`modules/showdesktop`) | KDE Show Desktop and `Zren/plasma-applet-win7showdesktop` | June 2026 (6.6/6.7) | any 6 |
| Lock screen (`modules/lockscreen`) | plasma-workspace `lookandfeel/org.kde.breeze/contents/lockscreen` | 6.8.2 | older than 6.8 still loads (see below) |
| Window rounded corners & compositor materials (`modules/windowmanager/roundedcorners`) | `matinlotfali/KDE-Rounded-Corners` (`GPL-3.0-or-later`) | KWin 6 `OffscreenEffect` architecture | 6.8 |

The Start menu retains Jeysef's credited QML files and KDE-derived Kicker helpers in `modules/startmenu/ui/`. Historical menu ancestry is recorded in [ATTRIBUTION.md](../ATTRIBUTION.md); it is not a list of current runtime dependencies. The Kicker models are private Plasma APIs and may change between versions.

Exact upstream commits were not recorded when the older forks were made
(mid-2026); the "based on" versions come from the build machine's Plasma
at the time and from comparing files with upstream tags. From now on,
record the tag or commit in this table whenever a component is synced.

## What we changed

- **System tray**: a C++ `Plasma::Containment` like upstream; the changes
  include the Windows 11 status icon row and independent Quick Settings and
  hidden-icon flyouts. The current `main.qml` is maintained in
  `modules/systemtray/ui/`. 6.8 port: applets are owned through
  `std::unique_ptr`; compatibility with earlier ABIs is component-specific.
- **Taskbar**: Windows 11 window previews (our own floating tooltip
  window, `floatingtooltipdialog.cpp`, shown as a tooltip so it never takes
  keyboard focus), hover tiles, window-shaped preview cards, Win+1..9
  registered by the applet itself (Plasma 6.8 moved these shortcuts into
  the stock task manager), a Chromium logo guard. `backend.cpp` and the
  smart launcher files are upstream's.
- **Digital clock**: Windows 11 flyout (big time, calendar with month,
  year and decade zoom, picked day's agenda). Time zones and the calendar
  plugins use stock Plasma's plugins
  (`org.kde.plasma.private.digitalclock`, `org.kde.plasma.workspace.calendar`).
  Stock's "Add…" button is left out on purpose: it opens the preferred
  `text/calendar` app, which on Fedora with KOrganizer is KOrganizer's file
  viewer (`korganizer --view %u`), so it does nothing without a file.
- **Show desktop**: a thin sliver at the end of the taskbar.
- **Lock screen**: Windows 11 layout; the password logic follows stock
  6.8.2. `ActiveScreenMonitor` (kscreenlocker 6.8+) is loaded through
  `ScreenMonitor.qml`, so on older Plasma the prompt simply stays shown on
  every screen.
- **Window rounded corners & compositor materials**: adapted from
  `matinlotfali/KDE-Rounded-Corners` (`GPL-3.0-or-later`, copyright and
  attribution headers preserved in `modules/windowmanager/roundedcorners/`),
  rewritten around KWin 6.8's `colormanagement.glsl`, partition-of-unity
  8/4 DIP SDF corner clipping, 1 DIP surface/accent strokes, Direct2D
  perceptual-sRGB `AcrylicLuminosity` + grain backdrop composition, modal
  `Smoke` dimming, and analytical SDF `ThemeShadow`.

## Resource provenance

Static comparison of repository snapshot `ec96328d3e7d00700f986119c98145196ff7590f`:

- The complete tracked tree contains 2,957 blobs. All 2,178 entries under `native-assets/` are accounted for by the three import manifests: 2,084 listed outputs, 91 cursor aliases and three manifests. No unlisted or missing output paths were found. This is a path-coverage check, not independent verification of every SHA-256 digest against the original Windows ISO.
- The 53 Plasma atlas SVGs and 11 Aurorae SVGs were included in the whole-tree Git blob comparison. Of these, 33 atlas files and 10 decoration files match the predecessor Jeysef/KDE-Windows-Modern. This establishes identical content, not the original artist.
- Four atlas SVGs also match Win11OS-kde: `dialogs/1.svg`, `widgets/monitor.svg`, `widgets/plot-background.svg`, `widgets/scrollwidget.svg`. Their ultimate source remains unverified. Three other atlas files, `widgets/dragger.svg`, `widgets/media-delegate.svg` and `widgets/picker.svg`, match KDE libplasma's Breeze theme in v6.0.0 as well as the predecessor. Shared files must not automatically be attributed to whichever theme was checked first.
- Two Bloom wallpapers match Win11OS-kde, but the core import manifest identifies their original paths as `Web/Wallpaper/Windows/img0.jpg` and `Web/Wallpaper/Windows/img19.jpg`, with identical recorded source/output SHA-256 values. The wallpaper credit belongs to Microsoft, not a theme that also distributes those images.
- Exact comparisons against Eleven-icon-theme, Fluent-icon-theme, Win11-icon-theme and We10X-icon-theme found no matching nonempty regular native asset blobs in the compared default-branch trees. The predecessor's icon packs are not listed as active dependencies. This comparison does not prove that no modified derivative exists.
- Matches involving empty sound-disable markers and cursor symlink targets are not evidence of copied artwork. The cursor import manifest records Windows cursor sources separately from standard Linux alias names.
- The Kvantum template still contains the Vince Liuice / Tsu Jan credit. The Start and Show Desktop implementations still contain upstream source notices. Preserve applicable copyright and license terms regardless of visual changes or whether a component is installed by default.

Evidence is evaluated in this order: recorded source paths and import manifests; explicit file copyright/license headers; documented predecessor history; then content comparison. A byte-for-byte match is evidence of shared content only. An unmatched hash, especially for edited, regenerated or compressed artwork, is not evidence of independent authorship. The original ISO and a full historical derivation of every file were not independently audited.

## Updating to a new Plasma version

1. Read what changed upstream since our base, for example:
   `git log --oneline v6.8.0..v6.9.0 -- applets/systemtray` in a
   plasma-workspace checkout.
2. Port the changes that matter by hand; keep ours on top.
3. Build (`./install.sh systray`, `./install.sh icontasks`), run
   `./verify-all.sh` and the live tests in `tests/` on the desktop.
4. Update the "Based on" column above.

