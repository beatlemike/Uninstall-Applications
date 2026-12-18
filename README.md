<img src="Uninstall%20Applications%20Icon.png" alt="Uninstall Applications" width="128">

# Uninstall Applications
![platform][platform-Jamf-shield] ![language][language-zshell-shield] ![ui][ui-swiftDialog-shield]

**macOS** script for use in **Jamf** that lets users select and remove installed applications from a swiftDialog interface.

---

## Overview

| Script | Self Service | App Picker | Confirmation | Excluded Apps | Logging |
|--------|-------------|------------|--------------|---------------|---------|
| [Uninstall Applications.zsh](Uninstall%20Applications.zsh) | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Scrapes all `.app` bundles from `/Applications` and presents them in a swiftDialog checkbox picker
- Filters out a configurable list of excluded apps (managed tools, security agents, etc.)
- Requires the user to confirm their selection before anything is deleted
- Removes selected apps from `/Applications` and logs each removal
- Shows a completion dialog listing what was uninstalled

---

## Where It Looks

**Applications directory:**
```
/Applications/
```

**System-level paths:**
- `/usr/local/bin/dialog`
- `/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/TrashIcon.icns`
- `/var/tmp/ORGUninstallApp.*` (temp files, cleaned up on exit)

**Log file:**
```
~/Library/Logs/ORG/Uninstall Applications <date>.log
```

---

## How It Works

1. **Build the app list**
   - Finds all top-level `.app` bundles in `/Applications`
   - Strips any apps matching the excluded list (from Parameter 4 or the built-in default)

2. **Present the app picker**
   - Displays a swiftDialog checkbox window with app icons, system info in the infobox, and a Next/Cancel button pair

3. **Confirm deletion**
   - Shows the selected apps in a confirmation dialog with a Delete/Cancel button pair before anything is removed

4. **Delete and report**
   - Removes each confirmed app with `rm -rf` and logs the result
   - Shows a completion dialog listing what was uninstalled

---

## Usage

Intended to be deployed as a Jamf policy:

- Must be run as root
- Self Service (Software Center) only — user interaction required
- Requires swiftDialog installed at `/usr/local/bin/dialog`
- Requires a logged-in user

**Parameters:**

| Parameter | Variable | Description | Default |
|-----------|----------|-------------|---------|
| Parameter 4 | `excluded_apps` | Comma-separated list of app names to hide from the picker | `Company Portal,Falcon,Jamf Connect,Self Service,Software Center,Desktop Notifications,Microsoft Defender` |

---

## Notes for Developers

- App names in `excluded_apps` must match exactly (no `.app` extension, no leading/trailing spaces after commas)
- The Self Service icon is located at runtime via `mdfind` using the bundle ID `com.jamf.selfserviceplus` — this handles renamed Self Service installs
- Temp files (`json_opts`, `tmp_file`) are created in `/var/tmp` and cleaned up by `exitScript` on every exit path
- The log directory is created under the logged-in user's home; falls back to `/Library/Logs/ORG` if no user is present

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
[ui-swiftDialog-shield]: https://img.shields.io/badge/ui-swiftDialog-yellow