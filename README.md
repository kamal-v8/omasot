# omasot — Screen Time Tracker for Omarchy

A lightweight screen time tracker plugin for the [Omarchy](https://omarchy.org/) shell bar. Shows your daily screen-on time at a glance and opens a theme-aware panel with daily, weekly, and per-app breakdowns plus Android-style screen time reminders.

## Features

- **Bar widget** — displays total screen time today (e.g. `2h 16m`); on a vertical bar it stacks the screen-time glyph over `2h` / `16m`, and follows transparent/glassy bar colors automatically
- **Daily view** — clean hourly bars from your first active hour through the current hour, with unused leading/trailing hours collapsed (`<08:00`, `>10:00`) and the peak hour highlighted in your theme accent
- **Weekly view** — Sun–Sat bars with week navigation, a right-hand scale axis, and a **FOCUSED / OVERALL** switch (`FOCUSED` shows `%` of overall screen-on time; `OVERALL` shows `%` of the 168h week); click a day bar to select it, or click again to jump straight to its app breakdown
- **App stats** — per-app usage for today or any day selected from the weekly chart (top 6 + `Other` with duration, `%` share, themed app icons, and an `UNATTRIBUTED` row so totals reconcile); **Show more** expands all apps and **Today** returns from a past day
- **Identity modes** — **Simple** records window class only (e.g. `zen`, `foot`); **Smart** resolves the foreground process inside terminals (e.g. `opencode` instead of `foot`), uses the game title for `steam_app_<id>`, and shortens reverse-DNS names
- **Private by design** — window titles are never stored except Steam game titles; fully local, no network access, owner-only (`0600`) state files
- **Tracking modes** — toggle in the panel header between **Active** (counts while display is on, unlocked, and a window is focused) and **Always** (counts all unlocked screen-on time)
- **Screen time reminders** — Android Digital Wellbeing style: after a configurable stretch of continuous use in one app (`5m` / `10m` / `20m` / `30m`, enabled by default), a floating pill shows the app icon, name, and today's usage (`firefox · Used for 30m`) and auto-hides after 12 seconds
- **Omarchy 4.5 / 4.6+ ready** — qualified `Commons.Color` / `Style` / `Border` theme tokens, `PlainText` rendering for untrusted window names, `centerEnd` default placement, and `Tab` / `Escape` keyboard panel integration

## Screenshots

| Daily view | Weekly view |
| --- | --- |
| ![Daily view](preview.png) | ![Weekly view](screenshots/weekly.png) |

| Per-app breakdown | Compact settings |
| --- | --- |
| ![Apps view](screenshots/apps.png) | ![Settings view](screenshots/settings.png) |

## Requirements

- **Omarchy 4.5 / 4.6+** with Quickshell
- **Python 3** (pre-installed on Omarchy)
- **hyprctl** (pre-installed on Hyprland / Omarchy)

## Installation

```bash
omarchy plugin add https://github.com/kamal-v8/omasot.git --enable
```

This clones the plugin into `~/.config/omarchy/plugins/omasot` and enables it in `centerEnd` (beside the clock) automatically.

Alternatively, clone manually and place it on the bar:

```bash
git clone https://github.com/kamal-v8/omasot.git ~/.config/omarchy/plugins/omasot
omarchy-shell shell rescanPlugins
omarchy plugin enable omasot
```

## Usage

- Click the widget in the bar to open the details panel.
- Press `Escape` to close it, or `Tab` / `Shift+Tab` to switch to neighboring bar panels.
- Use the **Active / Always** switch in the panel header to choose whether unfocused desktop time counts toward screen time.
- Switch between **DAILY**, **WEEKLY**, and **APPS**:
  - **Daily** shows today's total, peak hour, and hourly distribution (hover any bar for exact time).
  - **Weekly** shows Sun–Sat totals with `<` / `>` week navigation (`NOV 29 – DEC 5, 2026 · W49`) and **FOCUSED** / **OVERALL** comparison (`% focused` vs `% of 168h`). Click a day bar to select it, and click it again to inspect that day's apps.
  - **Apps** lists per-app time and `%` share for Today or the selected day (click **TODAY** in the header to return to Today).

### Settings

Click the gear icon (`󰒓`) in the panel header to configure:

- **WEEKLY / APPS / ICONS / REMIND** — show/hide tabs, themed app icons, and reminders
- **REMIND AFTER** — `5m` / `10m` / `20m` / `30m` continuous-use interval in one app
- **APP ID** — `Off` / `Simple` / `Smart` app attribution mode
- **HISTORY** — `30d` / `90d` / `6mo` / `12mo` retention (default `365` days)

### Screen time reminders

Modelled on Android's **Digital Wellbeing → Screen time reminders** (on by default, 30-minute interval). When triggered, a flat accent pill floats near the top of the screen reading `<app> · Used for <time>` and auto-hides after 12 seconds (or click it to dismiss early). Switching apps or locking/turning off the display starts a fresh session.

## Removal

```bash
omarchy plugin disable omasot
omarchy plugin remove omasot
```

Optionally remove the state files:

```bash
rm -f ~/.local/state/screentime.json ~/.local/state/screentime.json.lock ~/.local/state/screentime.json.reminder
```

## How It Works

1. A `keepLoaded` background **service** (`Service.qml`) runs `tracker.py tick` every 5 seconds.
2. Each tick checks Hyprland monitor DPMS / lock state (`hyprctl -j monitors`) and focused window (`hyprctl -j activewindow`), crediting elapsed seconds (clamped to `[0, 60]` across sleeps).
3. Data is stored in `~/.local/state/screentime.json` (schema v2, seconds per hour + `_apps` per day) using `flock` and atomic `0600` writes with bounded reads and neutralized app names.
4. `BarWidget.qml` polls `tracker.py` every 15 seconds while the bar is visible and unlocked, and refreshes immediately when clicked.

## Testing & Validation

Run the Python unit tests (uses a temporary state file):

```bash
python3 -m unittest discover -s tests -v
```

Validate the plugin manifest and QML on Omarchy 4.5 / 4.6+:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/omasot
qmllint -I "$OMARCHY_PATH/shell" ~/.config/omarchy/plugins/omasot/*.qml
```

## External Dependencies

| Dependency | Purpose | Included in Omarchy? |
| --- | --- | --- |
| Python 3 | Data recording and reading | Yes |
| hyprctl | Presence and focused-window detection | Yes |

## License

[MIT](LICENSE)
