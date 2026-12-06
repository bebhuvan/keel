# Decisions

Numbered and append-only. Each says what was decided, why, and what was turned down.

## 1. A native Qt Quick app, built like Omarchy's own

C++ and Qt Quick, built with qmake into one binary and installed as an Arch package, the way Hype,
Omacut and Monologue are built. Qt is already on every Omarchy machine, so Keel adds no
libraries (its one extra package is a typeface; see 21). Rejected: an Electron or web app (hundreds of MB of memory for a status window), and a
terminal UI (the point was something friendlier than btop).

## 2. No Qt Quick Controls, Material or other styles

The window is plain Qt Quick: Text, Rectangle, a TextInput for search. Controls and styles load
more code and memory, and this design needs none of their widgets.

## 3. Software rendering, no GTK platform theme, no input-method module

Measured on this laptop: the GPU renderer added about 40 MB, Qt's GTK platform theme about 250 ms
of startup and more memory, and the Fcitx input-method module about 50 ms. A flat window of text and
rectangles draws just as fast in software, and Keel has no native dialogs and only one plain text
field. Result: about 50 MB and a window in roughly 0.2–0.4 s, down from 95 MB and 1 s. Rejected:
keeping the defaults "for correctness"; nothing Keel shows depends on them.

## 4. Read the kernel directly; spend processes only where there's no other way

Battery, temperature, fans, radios, brightness, processes and network all come from `/proc` and
`/sys`; the power profile from D-Bus; windows and monitors from Hyprland's socket. Processes are
started only for things with no file or socket (do not disturb, night light, volume, the Wi-Fi
name) and those are read every 10 seconds, not every 2. The process scan uses plain system calls
and remembers each process's program, so a steady machine costs one small read per process.

## 5. Every change goes through Omarchy's own commands

Switches and screens call the same scripts Omarchy's menus use, so state is remembered the same way
(rfkill for Bluetooth, Omarchy's flag files for stay-awake and monitor layout) and the bar and
notifications stay in step. Rejected: calling `bluetoothctl`, `hyprctl keyword` and so on directly,
which would drift from what Omarchy expects.

## 6. Plain words first, numbers second

The headline names the single most urgent problem (battery low, then heat, memory, disk, load) or
says the mode's calm line. It judges heat and load over the last six seconds so one spike doesn't
flash a warning. Battery is shown as the clock time it lasts until. A restart nudge appears after
seven days up. The disk warning fires below 5 GB or 5% free, not at a fixed percentage, because 92%
of a large disk can still be plenty.

## 7. Four fixed modes, opinionated on purpose

Everyday, focus, travel and night, each a fixed set of the six switches; anything else shows as
"custom". Travel keeps Wi-Fi on: being cut off is worse than the minutes it saves. Rejected:
user-editable modes for now; that's a settings screen this app deliberately doesn't have yet.

## 8. Ending things: polite first, force only when asked

Apps with a window are closed through Hyprland, like their own close button, so they can ask to
save. Background programs and single processes get SIGTERM after a confirmation, with SIGKILL
("force") offered in the same question. Only the user's own processes can be ended, never Keel
itself or PID 1. Window addresses must match `0x` plus hex before they reach Hyprland's Lua
dispatcher, so nothing else can be injected into that command.

## 9. The storage scan: native, parallel, saved

Disk use is measured by walking the home folder with `openat`/`fstatat` across all cores (folders
up to five levels down become separate tasks), never following links, never crossing into another
disk, and counting a hard-linked file once. Detail is kept four levels deep for anything over
64 MB, and the result is saved to `~/.cache/keel/storage.json`, so the page opens instantly and a
rescan is the user's choice. On this laptop (5.3 million files) a scan takes about 42 s against
69 s for `du -sx`. A "100× faster than disktree" scan isn't possible: every file must be looked at,
and the disk sets that pace. Sizes are before compression, as `du` reports; the page says so when
the disk compresses (btrfs `compress=`). Getting compressed sizes needs root (`compsize`).
Rejected: shelling out to `du` or `gdu` (slower, or another dependency) and scanning the whole
system (needs root, and the user's files are what they can act on).

## 10. Emptying the trash is the only deletion, and it asks

Keel deletes nothing except the trash, only when asked, after a confirmation that says it can't be
undone. Everything else on the storage page opens the folder in the file manager instead.
Rejected: one-click cache cleaning, since apps differ in what's safe to remove.

## 11. Light and dark, with Keel's own surfaces

Keel takes the accent and the light/dark mode from the Omarchy theme, but its surfaces are its own
pure white or neutral near-black, so a cream or tinted theme still gives a clean window. `t` flips
light and dark until Keel closes. Rejected: copying the theme's background colour.

## 12. English only, for now

The Omarchy app template supports 50 languages; Keel's text is English only because its one user
reads English. Every string is in one place per file, so translation can be added later.

## 13. The name and mark

"Keel": the part of a ship that keeps it steady and upright, fitting a calm command center. The
mark is a waterline over a hull and its keel. No Arch package or command uses the name.

## 14. Free up space: only what's safe, measured first, one prompt

The button opens a list of what it would clear, each measured, and clears what's ticked: trash,
thumbnails, AUR build leftovers, old package versions (keeping the last two, so a downgrade still
works), system logs older than two weeks, and, unticked by default, developer download caches
(npm, pip, uv, Gradle, Cargo, Go), which cost a re-download. The paths are a fixed list in
`Cleanup::folders`, and a folder is emptied only if its real location is exactly that path, so a
planted symlink can't redirect the deletion. Rejected: browser caches (unsafe while the browser
runs), orphaned packages (removing software is a decision, not a clean-up), and anything found by
pattern rather than by name.

## 15. Admin steps go through one installed helper with its own prompt

Battery care and the system half of free up space run `pkexec /usr/lib/keel/keel-helper …`. The
helper accepts only `clean-system packages|logs` and `battery-care on|off`, and a polkit policy
gives the password prompt a plain message. Rejected: `pkexec sh -c …`, whose prompt only says
`/bin/sh`, so the user can't tell what they're approving, and which would run any command line.
Run from the build folder these features say they need the installed package.

## 16. Battery care writes Omarchy's charge-threshold rule

It stops charging at 80% and resumes below 75%. It's kept across restarts by
`/etc/udev/rules.d/99-battery-charge-threshold.rules`, the same file and format already present
(disabled) on this machine, and switched off by renaming it back to `.disabled`.

## 17. "Battery hogs" means processor time since each app opened

Keel only runs while its window is open, so it can't know what drained the battery since you
unplugged; that needs a background service, which Keel deliberately isn't (decision 4). Total
processor time since each app started is the next best measure of drain, and the page says which
it is.

## 18. Lessons from the first security review

A fresh-eyes review (kept in `build/security-review.md`, not committed) found the following, all
now fixed and tested:

- The "end?" question remembered a list position while the list re-sorted. It now carries the
  exact `[pid, start time]` pairs and window addresses, and each pid's start time is checked again
  before a signal is sent.
- The trash could be emptied through a symlinked parent (fixed by decision 14's rule).
- Names from outside (Wi-Fi, files, processes, devices) were drawn as rich text, which could load
  remote images. Every label is now `PlainText`, and the few styled ones escape anything not
  written by Keel.
- A tree tens of thousands of folders deep crashed the scanner. It now stops entering at 512
  levels and raises its open-file limit.
- A hung network drive inside the home folder could hang the scan, and keep Keel running after
  its window closed. Mounts are skipped by name before they're touched, and closing never waits
  on a stuck scan.
- uwsm, `start-hyprland` and other session programs could be ended, and interpreter scripts shared
  one group. Session programs are refused everywhere, scripts are grouped by name, and the
  question says how many processes it will end.
- Releases are built with makepkg's hardening flags; CI and a secrets scan run `bin/verify`.

## 19. Free up space removed (supersedes 10 and 14, narrows 15)

Built, then taken out the same day. On this laptop the safe items freed about 100 MB of 36 GB
free; the only large item, developer caches, just gets downloaded again; and the real space (one
445 GB folder) needs a person's judgment, which no button can make. Meanwhile it was the only
feature that deleted files, and it needed an admin helper and password prompt for old packages and
logs. Keel now shows where the space went (biggest folders, what grew, big untouched files) and
opens the folder; deciding what to delete stays with the user in their file manager. The helper
from decision 15 now does battery care only. Git history (commit 69991e7) keeps the removed code
if it's ever wanted back. Rejected: keeping only "empty the trash", since even that is a delete
path to secure for a folder that's usually near empty.

## 20. Screen switching hardened; mirror removed

After a real Hyprland 0.56.2 crash in `CMonitor::changeWorkspace` caused by overlapping Lua
reloads and a collision with a local `omarchy-display-guard` service, screen switching now offers
only **both screens** and **monitor only** (no mirror), runs one reload at a time and waits for
Hyprland's `j/monitors all` to settle before unlocking, and delegates to `~/.local/bin/omarchy-display-guard --toggle`
when that service is present so preference flags never fight. The `e` shortcut is scoped to Overview.

## 21. A plain, exact look: one grid, rules not boxes, one typeface, one warm colour

The first design read as generic: everything in a code font at nearly one size, the theme accent on
every meter and button, segmented block meters, solid bar graphs with no scale, and three column
grids that didn't line up. The overview also didn't fit a tiled window, hiding the busiest apps.

Now, after Braun instruments, Swiss print and Apple's own apps:

- **One grid.** Every page is a stack of `Section` rows: a hairline, a label in a 120 px left column,
  content to its right. Pages scroll when the window is short.
- **Rules, not boxes.** No filled panels or cards; thin lines separate sections and rows.
- **One typeface, Inter**, with Inter Display for the large headline and figures, and tabular
  figures everywhere so numbers line up. It comes from Arch's `inter-font` package (OFL, maintained
  by the distribution) rather than a copy in the repo; without it Qt falls back to the system sans.
  Rejected: staying in JetBrains Mono (monospace prose is what made it feel like a terminal), and
  bundling the font files (a binary blob to keep current, when Arch already does).
- **Colour means something.** White or near-black surfaces, three greys for text, and one orange
  (`theme.warn`) used only for what needs looking at: a warning headline, a gauge over its limit, an
  app using half the processor, a full disk. On means a filled ink lamp, not colour. The Omarchy
  accent marks the picked row and the mark. The green "good" colour is gone.
- **Instrument parts, not widgets.** Gauges with tick marks, indicator lamps, faders with a cap,
  and line traces with a dot on the latest value, all hand-drawn because decision 2 still holds.
- **Sentence case and proper units.** Keel's words are now written "All calm." and "21.3 GB", in
  the C++ that produces them, not patched in the window. Names from outside (networks, monitors,
  devices) are shown as they are, no longer lowercased.

Rejected along the way: a standard dashboard of metric cards and sparklines (generic), and three
concept designs (prose with clickable words, a waterline with depth soundings, a seismograph strip)
that were clever before they were clear.

## 22. v0.2: Lighter at startup, quieter in the background, more capable on Details and Storage

- **Faster and lighter by removing work, not just tuning it.** Details, Storage, and the shortcuts
  overlay now lazy-load via `Loader` (shortcuts unload completely when closed), hidden `Trace`
  canvases skip repaints, `/proc/<pid>/stat` parses with zero heap allocations, `/sys/class/rfkill`
  paths are cached, Storage skips process/Hyprland polling while open, and the parallel disk scan
  batches atomic file counters per directory.
- **Attention banner removed.** Polling `systemctl --failed` spawned three subprocesses every 10 s
  only to nag permanently on Overview about background timers. Removing it makes Overview calmer
  and cuts background forks.
- **Details upgraded without bloat.** Full-width `136 px` Processor trace with scale and a compact
  per-core strip beneath, paired `92 px` Memory and combined Network (Down + Up) traces, a bordered
  Find box, `Space` to pause sampling, `G` to toggle grouped apps vs. individual PIDs, and an
  on-demand single-line command readout for the selected PID.
- **Config-driven Reclaim actions (`~/.config/keel/actions.json`) + reversible Trash.** Instead of
  hardcoding personal cleanup paths into Keel, Storage reads optional user-defined reclaim actions
  (argv arrays, never `sh -c`) that dry-run asynchronously and confirm before applying. Folder rows
  offer reversible Move to Trash, and the Trash hog card offers confirmed Empty Trash.
