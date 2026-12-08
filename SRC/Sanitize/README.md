# sanitize

**Make file and folder names safe to copy.**

`sanitize` is a Bash command-line tool that checks every file and folder in a directory, including all subfolders, and renames any name that can cause errors when copying, archiving, syncing or moving data to another system.

Version **1.2.0** · Tested on **Ubuntu 26.04 LTS**

---

## Table of contents

- [Why use it](#why-use-it)
- [Use cases](#use-cases)
- [What it changes](#what-it-changes)
- [Installation](#installation)
- [Usage](#usage)
- [Options](#options)
- [Examples](#examples)
- [Sample output](#sample-output)
- [Recommended workflow](#recommended-workflow)
- [Safety features](#safety-features)
- [Testing](#testing)
- [Exit codes](#exit-codes)
- [Updating and uninstalling](#updating-and-uninstalling)
- [Changelog](#changelog)
- [Troubleshooting](#troubleshooting)
- [Requirements](#requirements)
- [Author and copyright](#author-and-copyright)

---

## Why use it

File names containing spaces, brackets, accented letters or symbols often break things:

- `cp`, `scp` and `rsync` fail, or need careful quoting
- Copying to a USB drive or a Windows machine fails because of characters like `? : * " |`
- Hidden tabs, newlines, double or trailing spaces make names impossible to type or match
- A name starting with `-` is read as a command option (`rm -file.txt`)
- Python, MATLAB, ROS and other tools fail to open paths with unusual characters
- Archives (`zip`, `tar`) show garbled names on another computer

`sanitize` fixes all of these in one command and lets you preview every change before anything is renamed.

## Use cases

- **Research datasets:** clean experiment logs, recordings and images before sharing or processing them in scripts
- **Robot / sensor data:** tidy up bag files, logs and exported CSVs before copying them to another machine
- **Backups and transfers:** prepare folders before `rsync`, `scp`, cloud upload, or copying to a USB or NTFS/exFAT drive
- **Downloads and email attachments:** fix names like `Report (final) v2!.pdf`
- **Cross-platform sharing:** make names that work on Linux, Windows and macOS
- **Automation:** make every path safe to use in Bash, Python or MATLAB scripts without quoting

## What it changes

By default, **single spaces between words are kept**, so `my file.txt` stays as it is. Only whitespace that causes problems is fixed.

| Problem | Before | After (default) | After with `-u` |
|---|---|---|---|
| Single space between words | `my file.txt` | `my file.txt` *(kept)* | `my_file.txt` |
| Double spaces | `a  b.jpg` | `a b.jpg` | `a_b.jpg` |
| Tabs / newlines | `new⏎line.txt` | `new line.txt` | `new_line.txt` |
| Leading / trailing spaces | `␣lead.txt` | `lead.txt` | `lead.txt` |
| Space before the extension | `trail .txt` | `trail.txt` | `trail.txt` |
| Special characters `& ( ) [ ] ' # ! ? :` etc. | `report final!.pdf` | `report final.pdf` | `report_final.pdf` |
| Accented / Unicode letters | `café menu.txt` | `cafe menu.txt` | `cafe_menu.txt` |
| Names with no ASCII equivalent | `日本語.txt` | `unnamed.txt` | `unnamed.txt` |
| Leading dash | `-weird name.sh` | `weird name.sh` | `weird_name.sh` |
| Repeated or stray underscores | `double__under.txt` | `double_under.txt` | `double_under.txt` |
| Folders (renamed too) | `My Folder (old)/` | `My Folder old/` | `My_Folder_old/` |
| Hidden files keep their dot | `.hidden  stuff/` | `.hidden stuff/` | `.hidden_stuff/` |
| Name already taken | `a&b.jpg` (with `a_b.jpg` present) | `a_b_1.jpg` | `a_b_1.jpg` |

Allowed characters after cleaning: `A–Z a–z 0–9 . _ -` and single spaces (no spaces at all with `-u`).

> **Default or `-u`?** Single spaces are fine for copying, USB drives, Windows and cloud storage. Use `-u` for folders processed by shell scripts or command-line tools, where every space would need quoting.

---

## Installation

### System-wide (recommended, works with `sudo sanitize`)

1. Go to the folder that contains the downloaded file:
   ```bash
   cd ~/Downloads
   ```

2. Install it as a system command. `-D` creates `/usr/local/bin` if it does not exist yet.
   ```bash
   sudo install -D -m 755 sanitize.sh /usr/local/bin/sanitize
   ```

3. Open a **new terminal** and check the installation:
   ```bash
   which sanitize          # /usr/local/bin/sanitize
   sanitize -help
   sudo sanitize -help
   ```

### For your user only (no `sudo` needed)

```bash
mkdir -p ~/.local/bin
install -m 755 ~/Downloads/sanitize.sh ~/.local/bin/sanitize
```

Open a new terminal, then run `sanitize -help`.

> A copy in `~/.local/bin` works as `sanitize` but **not** as `sudo sanitize`, because `sudo` only searches system folders such as `/usr/local/bin`.

### Run without installing

```bash
chmod +x sanitize.sh
./sanitize.sh -help
```

---

## Usage

```
sanitize [OPTIONS] [DIRECTORY]
```

`DIRECTORY` defaults to the current directory. All subfolders are always included.

Use `sudo` only for folders your user cannot write to (system folders, or files created by root or Docker). For your own files, plain `sanitize` is safer. Renaming as root does not change who owns the files.

## Options

| Option | Description |
|---|---|
| `-n`, `--dry-run` | List every file/folder that would be renamed, with its new name and the reason. **Nothing is changed.** |
| `-a`, `--analyze` | Analyse the tree and report how many names need renaming, split by type of problem. **Nothing is changed.** |
| `-a -n` | Show both the analysis report and the full list. |
| `-u`, `--underscore` | Strict mode: replace **every** space with `_` (`my file` → `my_file`). Can be combined with `-a` / `-n`. |
| `-y`, `--yes` | Rename without asking for confirmation. |
| `--no-color` | Plain output without colours (or set `NO_COLOR=1`). |
| `-h`, `-help`, `--help` | Show help and documentation. |
| `-v`, `--version` | Show the version. |
| *(no option)* | Show the plan, ask `[y/N]`, then rename. |

## Examples

```bash
sanitize -a                  # How many names in this folder need fixing?
sanitize -n                  # Which ones, and what will they become?
sanitize -a -n ~/data        # Both, for another folder
sanitize                     # Rename here (asks before changing anything)
sanitize -y ~/data           # Rename in ~/data without asking
sanitize -u -n               # Preview strict mode (all spaces -> _)
sanitize -u                  # Apply strict mode
sudo sanitize /opt/shared    # Folder owned by root
sanitize -n > changes.txt    # Save the preview to a file (no colour codes)
```

## Sample output

**Analysis (`sanitize -a`)**

```
================================================================
  sanitize v1.2.0  -  make file names safe to copy
  (c) 2026 Jogesh S Nanda @ RIL and InSpire Lab, IISc
================================================================
  Mode                     : Analyze (read-only, nothing will be renamed)
  Target                   : /home/user/data
  Spaces                   : single spaces kept (use -u to replace them with _)
  Started                  : 2026-11-23 18:05:12

Step 1/3  Scanning
----------------------------------------------------------------
[INFO]  Collecting files and folders (the .git folder is skipped) ...
[INFO]  Found 21 item(s).

Step 2/3  Checking names
----------------------------------------------------------------
[INFO]  Checked 21 item(s): 14 need renaming, 7 already clean.

Analysis report
----------------------------------------------------------------
  Items scanned            : 21 (17 files, 4 folders)
  Already clean            : 7
  Need renaming            : 14 (66.7% - 12 files, 2 folders)

  Problems found (one name can have several)
    Bad whitespace         : 5 tabs, double/leading/trailing spaces
    Special characters     : 5 & ( ) [ ] ' # ! ? ...
    Non-ASCII characters   : 3 é ü 日本 emoji ...
    Leading dash '-'       : 1
    Tidy-up only           : 1 double/trailing '_' etc.
    Name conflicts         : 1 will get a _1, _2 suffix
```

**Preview (`sanitize -n`)**

```
Items to be renamed (14)
----------------------------------------------------------------
  [ 1] ./Ünïcödé file.TXT
      -> Unicode file.TXT  (non-ascii)
  [ 3] ./-weird name.sh
      -> weird name.sh  (leading-dash)
  [ 5] ./trail .txt
      -> trail.txt  (whitespace)
  [ 8] ./My Folder (old)/report final!.pdf
      -> report final.pdf  (special)
  [12] ./a  b.jpg
      -> a b.jpg  (whitespace)
  ...
```

**Rename (`sanitize`)**

```
Step 3/3  Renaming
----------------------------------------------------------------
[INFO]  14 item(s) will be renamed (12 files, 2 folders).
[ ?? ]  Rename 14 item(s) in /home/user/data? [y/N] y
  [ 1/14] OK    ./Ünïcödé file.TXT  ->  Unicode file.TXT
  [ 2/14] OK    ./x _ y.txt  ->  x y.txt
  ...

Summary
----------------------------------------------------------------
  Items scanned            : 21
  Renamed                  : 14
  Failed                   : 0
  Unchanged                : 7
  Elapsed                  : 0s

[ OK ]  Done. All names in /home/user/data are now safe to copy.
```

## Recommended workflow

1. `sanitize -a` to see how big the problem is
2. `sanitize -n` to review every change (pipe to `less` for long lists)
3. `sanitize` to apply, answering `y` at the prompt

For important data, try it on a copy first:

```bash
cp -a ~/my_data ~/my_data_copy
sanitize -n ~/my_data_copy | less
sanitize ~/my_data_copy
```

## Safety features

- **Preview first:** `-n` and `-a` never change anything
- **Asks before renaming:** a `[y/N]` prompt (skip it with `-y`)
- **Never overwrites:** clashing names get `_1`, `_2`, ... added, both against existing files and against other planned renames
- **Folders are handled safely:** contents are renamed before their parent folder, so no path breaks part-way through
- **Git-safe:** `.git` folders are skipped
- **Hidden files** keep their leading dot
- **Ctrl+C** stops cleanly with a clear message
- **Any file name works**, including names containing spaces, tabs or newlines
- **Fast:** names that are already clean are skipped without running external commands

> ⚠️ Renaming is permanent. Scripts, code, links or config files that refer to the old names must be updated by hand.

## Testing

Create a throwaway folder with problem names and try every mode:

```bash
mkdir -p ~/sanitize_test && cd ~/sanitize_test
mkdir -p "My Folder (old)/sub dir#2" ".hidden stuff" "clean_dir"
touch -- "My Folder (old)/report final!.pdf" \
         "My Folder (old)/sub dir#2/café menu .txt" \
         "-weird name.sh" "a&b?.jpg" "a_b.jpg" "a  b.jpg" \
         $'new\nline.txt' "ok name.txt" ".hidden stuff/x y.md" \
         "日本語.txt" "Ünïcödé file.TXT" "double__under.txt" \
         "trail .txt" "clean_dir/fine.py"

sanitize -a          # analysis report
sanitize -n          # list of old -> new names ("ok name.txt" is NOT listed)
sanitize -u -n       # strict mode preview ("ok name.txt" -> "ok_name.txt")
sanitize             # answer n -> nothing changes; run again, answer y
find . | sort        # check the result
sanitize -a          # expect: all names are already clean

cd ~ && rm -rf ~/sanitize_test
```

## Exit codes

| Code | Meaning |
|---|---|
| `0` | Success, or nothing to do |
| `1` | Invalid option or directory, or at least one rename failed |
| `130` | Interrupted with Ctrl+C |

## Updating and uninstalling

**Update** by installing the new version over the old one:

```bash
cd ~/Downloads
sanitize -v                                                # old version
sudo install -D -m 755 sanitize.sh /usr/local/bin/sanitize
hash -r                                                    # forget the old path cache
sanitize -v                                                # new version
```

`install` replaces the old file in place, so there is nothing to remove first.

**Uninstall:**

```bash
sudo rm /usr/local/bin/sanitize          # system-wide install
rm ~/.local/bin/sanitize                 # user-only install
```

## Troubleshooting

| Problem | Fix |
|---|---|
| `install: invalid target '/usr/local/bin/sanitize'` | The folder is missing. Use `-D`: `sudo install -D -m 755 sanitize.sh /usr/local/bin/sanitize` |
| `sanitize: command not found` | Open a new terminal. If it still fails, run `echo $PATH` and check that it contains `/usr/local/bin` (or `~/.local/bin` for a user install). |
| `sudo: sanitize: command not found` | Install to `/usr/local/bin` (not `~/.local/bin`), and check that `sudo grep secure_path /etc/sudoers` lists `/usr/local/bin`. |
| `Permission denied` when running | Make it executable: `sudo chmod 755 /usr/local/bin/sanitize` |
| `FAIL ... (permission denied or file busy)` | You don't own those files. Run with `sudo`, or close programs that are using them. |
| Accented letters become `_` instead of plain letters | `iconv` is missing. Install it with `sudo apt install libc-bin`. |
| Odd symbols in the output, such as `^[[32m` | Your terminal doesn't support colours. Use `--no-color`. |

## Changelog

| Version | Changes |
|---|---|
| **1.2.0** | Single spaces are now allowed in names. Tabs, newlines, double, leading and trailing spaces and spaces before the extension are still fixed. Added `-u` / `--underscore` strict mode (all spaces → `_`). |
| 1.1.0 | Added `-n` (list), `-a` (analyse), `-help`, the confirmation prompt, coloured progress output and the summary report. |
| 1.0.0 | First version. |

## Requirements

- Linux with **Bash 4.4+** (tested on Ubuntu 26.04 LTS)
- Standard tools: `find`, `sed`, `tr`, `grep`, `awk`, `mv`
- Optional: `iconv`, for converting accented letters (`é` → `e`); included in Ubuntu by default

---

## Author and copyright

**Author:** Jogesh S Nanda
**Affiliation:** RIL and InSpire Lab, Indian Institute of Science (IISc), Bengaluru, India

Copyright © 2026 Jogesh S Nanda @ RIL and InSpire Lab, IISc.
All rights reserved.

No part of this software may be copied, modified or distributed without the author's permission.
