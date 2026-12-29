# Debian Kiosk Project Context

> **Purpose of this document:** Give an AI assistant a reliable, project-specific briefing so it can continue the Debian kiosk work without confusing it with adjacent projects, inventing decisions, or changing working components unnecessarily.
>
> **Status:** Context and operating rules compiled from the available project conversations and the currently inspected `deploy.sh` upload. This is not a claim that every current source file has already been audited. Items explicitly marked *unverified* must be checked against the GitHub repository and the machine before being changed.

## 1. Project identity and goal

This project is the **CP Company Debian kiosk / store-computer environment**.

The goal is to maintain a repeatable, reliable Debian installation for CP Company store computers, with a consistent desktop experience and the required operational tools already configured. The project includes the kiosk desktop configuration and the scripts/installers needed to deploy it to a machine.

The project is intended to support more than one store computer. Changes must therefore be reproducible and controlled: a change made on the development machine must be capable of being transferred to a target machine without losing required files, executable permissions, configuration, or working behaviour.

The immediate strategic goal is to move away from USB copying as the primary source/deployment mechanism and establish GitHub as the authoritative source for **the contents of every project-managed file**.

**First priority: establish the GitHub repository correctly and verify its reliability before changing the deployment architecture.** The repository must reflect the actual, working project files—not an imagined or newly redesigned version of the project.

## 2. Non-negotiable project rules

1. **GitHub is the source of truth for project-managed file contents.** Once the repository has been established and verified, an AI assistant must inspect the relevant GitHub file/commit before proposing or applying a content change. Local copies and pasted snippets are not authoritative if they conflict with GitHub.
2. **Do not assume the repository already exists.** As checked on 2026-12-29 through the connected GitHub account, `cp-transfer/debian-kiosk` was not found. The existing repository `cp-transfer/cuadre-app` is a separate project and must not be repurposed.
3. **Inspect before changing.** Read the actual scripts, manifest, repository tree, and relevant target-machine state. Do not infer script behaviour from filenames or earlier assistant descriptions.
4. **Preserve working functionality.** Avoid unrelated refactors, visual redesigns, dependency changes, or changes to the deployment flow unless they are required by a verified problem or explicitly requested.
5. **Do not change `appctl.sh`.** It is used by Polybar launchers to prevent multiple launches / multiclicks. It is an explicit protected boundary.
6. **Do not conflate separate projects.** The Windows ntfy boot/shutdown deployment is separate from this Debian kiosk project. Cuadre App is also a separate repository/application, although the kiosk has an installer and Polybar launcher integration for it.
7. **Do not invent missing files.** A validation error or an absent file must be investigated. Do not create an empty placeholder merely to satisfy a check.
8. **Keep user-specific data and secrets out of the repository.** Do not commit credentials, authentication tokens, private keys, or machine-specific secrets. Determine whether configuration files contain such data before adding them.
9. **Keep the user in control of changes.** Give exact commands and explain what they inspect or change. Do not claim a change was made on the user's machine unless the user ran it or an available tool actually performed it.
10. **Distinguish facts, proposals, and unresolved questions.** Earlier assistant suggestions are not agreements unless the user accepted them. Where the conversations do not establish a decision, mark it unresolved and ask only when it blocks the next action.

## 3. Environment

The known deployment/test machine is:

- Hostname: `CP-OFICINA`
- Linux user: `cpcompany`
- Project source directory: `/opt/kiosk`
- User configuration directory: `/home/cpcompany/.config` (scripts commonly refer to `$HOME/.config`)
- Operating system: Debian 13 (Trixie)
- Desktop environment/session: XFCE/Openbox arrangement
- Display/login manager: LightDM with autologin
- Panel: Polybar
- Desktop compositor/window-management setup includes Openbox and Conky.
- Printer: Gainscha GA-E200I thermal receipt printer, configured as CUPS queue `thermal`, using the project’s raster driver (`rastertopdt`).
- Remote connectivity: Tailscale.
- Firefox: Firefox ESR / kiosk-oriented profile named `cpcompany-kiosk` (reported version 157.0 in the project context).
- Target hardware discussed includes low-end store computers; examples include an i3-1005G1 with 4 GB RAM and an i5-6500T with 8 GB RAM. Do not assume all target machines have identical hardware.

The project has been described as a Debian 13 kiosk with a constrained store-computer environment. Keep startup and deployment operations robust on modest hardware.

## 4. Current `/opt/kiosk` source layout

The user supplied this inventory for `/opt/kiosk` on 2026-12-29. The reported `tree` summary was 19 directories and 82 files.

```text
/opt/kiosk
├── bootstrap
│   └── bootstrapv1.sh
├── desktop
│   ├── conky
│   │   ├── BKconky.conf
│   │   ├── conky.conf
│   │   ├── conky-layout.lua
│   │   ├── conky-left.conf
│   │   └── conky-right.conf
│   ├── openbox
│   │   ├── autostart
│   │   ├── menu.xml
│   │   └── rc.xml
│   ├── polybar
│   │   ├── aliasremmina.sh
│   │   ├── appctl.sh
│   │   ├── BK
│   │   │   ├── BKappctl.sh
│   │   │   ├── BKconfig.ini
│   │   │   ├── BKfirefox.sh
│   │   │   ├── BK_net.sh
│   │   │   ├── BKntfy_listener.sh
│   │   │   ├── BKntfy_marquee.sh
│   │   │   ├── chatgptlink
│   │   │   └── ori.remmina.sh
│   │   ├── bluetooth.sh
│   │   ├── bt-audio-switch.sh
│   │   ├── bt-watch.sh
│   │   ├── click_feedback.sh
│   │   ├── config.ini
│   │   ├── cuadre_launcher.sh
│   │   ├── desktop_indicator.sh
│   │   ├── launch_remmina.sh
│   │   ├── net.sh
│   │   ├── ntfy_listener.sh
│   │   ├── ntfy_marquee.sh
│   │   ├── ntfy_testmsg
│   │   ├── offntfy.sh
│   │   ├── open-taskman.sh
│   │   ├── printer_test.sh
│   │   ├── rcmin.sh
│   │   ├── remmina.sh
│   │   ├── tailscale_info.sh
│   │   ├── tailscale_pruebaLclick.sh
│   │   ├── tailscale_restart.sh
│   │   ├── tailscale_status.sh
│   │   ├── webshortcuts
│   │   │   ├── shortcuts.conf
│   │   │   └── webshortcuts.sh
│   │   └── ytmusic
│   │       ├── autoplay.log
│   │       ├── BK2yt_autoplay.sh
│   │       ├── BKyt_autoplay.sh
│   │       ├── yt_autoplay.sh
│   │       ├── yt_control.sh
│   │       ├── yt_launcher.sh
│   │       ├── yt_search.sh
│   │       └── yt_status.sh
│   ├── remmina
│   │   ├── plugins
│   │   └── remmina.pref
│   └── remmina_profiles
│       ├── copy-rdp-win.remmina
│       └── win-serv.remmina
├── firefox
│   ├── bookmarks.txt
│   ├── extensions
│   │   ├── close-window-button@nanpuyue.com.xpi
│   │   ├── langpack-es-MX@firefox.mozilla.org.xpi
│   │   └── uBlock0@raymondhill.net.xpi
│   ├── toolbar-state.json
│   ├── userChrome.css
│   └── user.js
├── installers
│   ├── install_anydesk.sh
│   ├── install_cuadre.sh
│   ├── install_firefox.sh
│   ├── install_printer.sh
│   ├── install_tailscale.sh
│   └── install_ytdlp.sh
├── printer
│   ├── install_thermal.sh
│   ├── logo.png
│   ├── printer_test.sh
│   ├── rastertopdt
│   ├── receipt-printer-linux-driver
│   │   ├── POS_Printer.ppd
│   │   ├── POS_Printer.ppd.gz
│   │   ├── rastertopdt
│   │   ├── ReceiptPrinterLinuxDriver.rar
│   │   └── setup
│   └── thermal.ppd
├── tools
│   ├── deploy.sh
│   ├── export.sh
│   └── manifest.list
├── VERSION
└── wallpapers
    ├── wallpaper-column.jpg
    └── wallpaper.jpg
```

This inventory is a user-provided snapshot, not a verified current Git tree. Re-run `tree`/`find` on the machine and compare with GitHub before migration.

### Directory responsibilities (based on names and prior project work)

- `bootstrap/`: first-stage machine preparation. Known entry point: `bootstrap/bootstrapv1.sh`.
- `desktop/`: source configuration and scripts copied into the user's live desktop configuration.
- `firefox/`: Firefox customisation inputs (bookmarks, extensions, CSS, preferences, toolbar state).
- `installers/`: optional component installers invoked by deployment (see the inspected `deploy.sh` behaviour below).
- `printer/`: thermal-printer driver, PPDs, installer and test assets.
- `tools/`: deployment/export scripts and package manifest.
- `VERSION`: project version marker; exact semantics are not yet established.
- `wallpapers/`: wallpaper assets.

Do not treat directory names as proof of exact runtime behaviour; inspect each relevant file.

## 5. Desktop components and integration context

### Openbox / XFCE / LightDM

The intended environment uses LightDM autologin and an Openbox-based kiosk desktop arrangement within the Debian/XFCE installation.

Source files in the supplied inventory:
- `desktop/openbox/autostart`
- `desktop/openbox/menu.xml`
- `desktop/openbox/rc.xml`

The deployed Openbox configuration is under `/home/cpcompany/.config/openbox`.

A previous assistant description referenced `desktop/openbox/start-desktop.sh`, but that file is **not present in the user's 2026-12-29 inventory**. The uploaded `deploy.sh` does require it. This is a confirmed source/validation mismatch that must be resolved by inspecting the actual startup design and history. Do not fabricate the file or remove the validation blindly.

The user's preferred deployment behaviour is to complete installation/deployment and validation before loading the desktop once, even if that means a blank screen during installation. The desired outcome is a complete kiosk without needing an extra reboot after deployment. Earlier accepted operating sequence was bootstrap as root, reboot, deploy as `cpcompany`, then reboot when that sequence was being discussed; later discussions specifically emphasized that deployment itself should not require a further reboot. Confirm the current intended operational sequence against the actual bootstrap and deployment scripts before changing it.

### Polybar

Polybar configuration and scripts live in `desktop/polybar/`, deployed to `~/.config/polybar/`.

The modules/scripts represented in the inventory include:
- network
- Bluetooth/audio
- desktop indicator and task manager
- Remmina
- printer test
- Tailscale status/actions
- ntfy listener/marquee/test message
- YouTube Music / yt-dlp / mpv controls
- Web Shortcuts
- Cuadre App launcher

**Protected file:** `desktop/polybar/appctl.sh` (and its deployed counterpart) must not be changed. It is used to prevent multiclicks/multiple launches. New or existing launchers that need this protection must use the existing mechanism; do not replace or rewrite it.

Cuadre's launcher is `desktop/polybar/cuadre_launcher.sh`. Its command is:

```bash
/home/cpcompany/cuadre-app/.venv/bin/python -m cuadre
```

The Cuadre module was intended to sit between Print Test and Screenshot and display a cash symbol (`$`). Do not change the agreed placement/icon unless explicitly requested.

Web Shortcuts work was integrated within the Polybar directory. The user's confirmation was that the files created/used for Web Shortcuts are inside Polybar and the only extra package installed for that feature was `python3-lz4`. Existing supporting commands/dependencies mentioned in the work include `rofi`, `wmctrl`, `xdotool`, `jq`, `notify-send`, `gdbus`, and `flock`; verify the current manifest and scripts before treating that list as complete or current.

The `BK/` files are backup/previous variants in the supplied inventory. Their purpose and whether they should remain tracked have not been fully established. Do not delete them merely because they are prefixed `BK`.

`desktop/polybar/ytmusic/autoplay.log` appears in the inventory. Whether it is a runtime log or an intentional tracked artifact must be verified before deciding how Git should treat it.

### Conky

Conky sources are in `desktop/conky/` and deploy to `~/.config/conky/`. The source inventory contains:
- `BKconky.conf`
- `conky.conf`
- `conky-layout.lua`
- `conky-left.conf`
- `conky-right.conf`

The project previously confirmed `conky-all` with Lua bindings (including Cairo/Imlib2/RSVG) was available; no separate Lua package was needed in that environment. Do not add a separate Lua package without evidence. The left/right configurations and layout file are part of the desktop visual setup.

### Remmina

Remmina configuration is sourced from:
- `desktop/remmina/`
- `desktop/remmina_profiles/`

The deployment destination for profiles is `$HOME/.local/share/remmina`. The supplied inventory lists `remmina.pref`, two `.remmina` profiles (`copy-rdp-win.remmina`, `win-serv.remmina`) and an empty `desktop/remmina/plugins/` directory.

Remmina profiles/configuration must be inspected for host-specific values, usernames, passwords, or other sensitive information before being committed. Git does not preserve empty directories; if the empty `plugins/` directory is operationally required, its creation must be handled deliberately. Do not assume it is required simply because it exists.

### Firefox

Firefox customisation inputs live under `/opt/kiosk/firefox/`. The supplied inventory contains:
- `bookmarks.txt`
- `toolbar-state.json`
- `userChrome.css`
- `user.js`
- extension `.xpi` files under `extensions/`

The Firefox installer is `installers/install_firefox.sh`. Earlier agreed install order for Firefox was: deploy `user.js`, CSS, extensions and toolbar state; initialise the profile; install bookmarks; apply final ownership; verify. The user explicitly rejected adding `sqlite3` as a manifest dependency for this work.

The known profile name is `cpcompany-kiosk`. Inspect the actual installer and profile state before changing profile discovery, ownership, extension installation, or bookmark handling. Check extension redistribution/licensing and inspect files for private data before publishing them.

### Thermal printer

The printer is a Gainscha GA-E200I thermal printer, known CUPS queue name `thermal`, using the project's raster driver `rastertopdt`.

Printer-related files are in `/opt/kiosk/printer/`, including:
- `install_thermal.sh`
- `printer_test.sh`
- `thermal.ppd`
- `rastertopdt`
- `logo.png`
- `receipt-printer-linux-driver/` containing PPD/driver/setup/archive files

There is also `installers/install_printer.sh`. The exact relationship between that installer and `printer/install_thermal.sh` must be inspected; do not assume they are duplicates or interchangeable.

The user has previously emphasized that the printer is an essential kiosk component. Printer installation and test behaviour must not be altered casually. A development machine may not have the POS printer attached, so a successful software test does not prove physical printing works.

### Tailscale, AnyDesk and yt-dlp

Installers listed in the inventory:
- `install_anydesk.sh`
- `install_tailscale.sh`
- `install_ytdlp.sh`

Tailscale scripts are present in Polybar. The project has used both `/usr/local/bin/yt-dlp` and Debian-packaged `/usr/bin/yt-dlp` on different machines/versions; avoid assuming one fixed installation path without checking the target. The YouTube Music integration uses `mpv`, `yt-dlp` and `playerctl`, with scripts under `desktop/polybar/ytmusic/`.

The exact current installer behaviour and version-selection rules are not established by the available evidence; inspect the scripts before altering them.

### ntfy

The Debian kiosk contains Polybar ntfy scripts:
- `ntfy_listener.sh`
- `ntfy_marquee.sh`
- `ntfy_testmsg`
- `offntfy.sh`
- older `BK` variants

The topic previously used in the kiosk context is `CP-APERTURA-CIERRE`.

**Do not confuse this with the separate Windows ntfy deployment project.** That separate project has Windows scheduled tasks and boot/shutdown notifications. Its implementation is not part of this Debian kiosk repository unless the user explicitly changes the scope.

## 6. Bootstrap, manifest, export and deployment workflow

Known paths:

```text
/opt/kiosk/bootstrap/bootstrapv1.sh
/opt/kiosk/tools/export.sh
/opt/kiosk/tools/deploy.sh
/opt/kiosk/tools/manifest.list
/opt/kiosk/VERSION
```

The intended division of responsibilities established in earlier project discussions is:

- `bootstrap/bootstrapv1.sh`: first-stage system preparation, run as root.
- `tools/manifest.list`: authoritative list of required Debian packages checked/installed by deployment, with `extrepo` handled in bootstrap rather than the deploy package list after the earlier repository configuration change.
- `tools/deploy.sh`: deploy user desktop configuration and run component installers.
- `tools/export.sh`: development-side export/transfer workflow used before the USB-based deployment process.
- `VERSION`: project version marker; exact use needs verification.

The historical workflow was:
1. Obtain the kiosk project files on the target machine.
2. Run `/opt/kiosk/bootstrap/bootstrapv1.sh` as root.
3. Reboot as required by bootstrap.
4. Run `/opt/kiosk/tools/deploy.sh` as user `cpcompany`.
5. Deployment completes package checks, installers, desktop configuration and validation; it should not reboot if it fails.

A later agreed operational preference was that the deployment should not need an additional reboot after it completes. The actual current scripts must be checked to establish the current sequence and whether this requirement has already been implemented.

### Inspected `deploy.sh` behaviour

The user uploaded `deploy.sh` on 2026-12-28. Its contents were inspected directly (442 lines). The following statements are based on that uploaded version; verify it against the current GitHub copy and machine copy before treating it as current.

- Uses `KIOSK="/opt/kiosk"`, `DESKTOP="$KIOSK/desktop"`, `CONFIG="$HOME/.config"`, and `MANIFEST="$KIOSK/tools/manifest.list"`.
- Exits if the manifest is missing.
- Reads the manifest line by line, skipping blank lines and lines beginning with optional whitespace followed by `#`.
- Uses `dpkg-query` to identify missing packages.
- If packages are missing, runs `sudo apt-get update`; if that fails, aborts.
- Installs missing packages individually with `sudo apt-get install -y`. It records failures and aborts if any package installation failed.
- Automatically discovers `*.sh` files directly inside `/opt/kiosk/installers`, sorts them alphabetically, and executes them. It records installer failures and aborts after the installer loop if any failed. This means installers are not simply documentation; they are active parts of deploy.
- Expects these source directories: `desktop/openbox`, `desktop/polybar`, `desktop/conky`, `desktop/remmina`, and `desktop/remmina_profiles`.
- Checks for these runtime files before copying:
  - `desktop/openbox/autostart`
  - `desktop/openbox/start-desktop.sh`
  - `desktop/polybar/config.ini`
  - `desktop/polybar/ntfy_listener.sh`
  - `desktop/polybar/bt-watch.sh`
  - `desktop/polybar/ytmusic/yt_launcher.sh`
  - `desktop/polybar/ytmusic/yt_autoplay.sh`
  - `desktop/conky/conky-left.conf`
  - `desktop/conky/conky-right.conf`
- Copies each desktop component by deleting and recreating the destination, then `cp -a "$source/." "$destination"`.
- Destinations:
  - Openbox → `$HOME/.config/openbox`
  - Polybar → `$HOME/.config/polybar`
  - Conky → `$HOME/.config/conky`
  - Remmina → `$HOME/.config/remmina`
  - Remmina profiles → `$HOME/.local/share/remmina`
- Applies `chmod +x` to:
  - `$HOME/.config/openbox/start-desktop.sh`
  - `$HOME/.config/polybar/ntfy_listener.sh`
  - `$HOME/.config/polybar/bt-watch.sh`
  - `$HOME/.config/polybar/ytmusic/yt_launcher.sh`
  - `$HOME/.config/polybar/ytmusic/yt_autoplay.sh`
- Performs executable-bit validation on those same five deployed scripts.
- Reboots using `systemctl reboot` only after all previous stages pass.

Important implications to investigate, not conclusions to implement automatically:

1. The 2026-12-29 source inventory does **not** contain `desktop/openbox/start-desktop.sh`, although the uploaded deploy script requires it and later executes/chmods/validates it. This is a confirmed mismatch in the supplied evidence and likely blocks deployment. Inspect the live startup chain and history to determine whether the check is stale or the source file is missing. Do not create an empty script.
2. The inventory shows `desktop/remmina/plugins/` as empty. Git does not track empty directories. Confirm whether deployment or Remmina actually requires it.
3. The deploy script deletes each destination directory before copying the source. This is destructive to any untracked/local-only content in those destination directories. Preserve this existing behaviour unless a specific, verified requirement calls for changing it; document the effect clearly.
4. The deploy script is intended to run as the normal user, with `sudo` used internally for package installation. Running it as root would make `$HOME` point to root's home and deploy configuration to `/root/.config`; do not instruct the user to run it with `sudo`.
5. The installer loop executes every `*.sh` directly in `installers/`. Any new shell script placed there becomes part of the deploy workflow automatically. Do not add helper scripts to that directory unless they are intended to run as installers.
6. The script ends with `systemctl reboot` after successful validation. This is inconsistent with the later stated preference that deploy should not require an additional reboot. Confirm whether the uploaded file is older than the current machine version and resolve this explicitly; do not silently rewrite it.

### Export and USB history

USB transfer has been the earlier way to move project files from development to target machines. The user reported:
- An upgrade test failed because executable permissions were not preserved in the USB copy.
- A fresh install reported missing files.
- The user wants GitHub to replace USB as the authoritative source and primary means of obtaining/updating project files.

A prior assistant proposed applying broad permissions during deployment. That was a proposal, not a confirmed implementation. Do not assume it has been applied. Git tracks executable mode for tracked files; using a Git checkout should avoid the common FAT32/exFAT permission-loss issue, but actual repository mode bits must still be audited and tested.

The contents of `bootstrapv1.sh`, `export.sh`, and `manifest.list` have not yet been directly inspected in the currently available source evidence. Their exact behaviour must not be invented. Audit them against GitHub before designing the replacement workflow.

## 7. Cuadre App integration — separate repository

Cuadre App is a separate cross-platform Python desktop application. Its canonical repository is:

`https://github.com/cp-transfer/cuadre-app`

It is not the Debian kiosk repository and must retain its independent versioning and update lifecycle.

The kiosk contains:
- `installers/install_cuadre.sh`
- `desktop/polybar/cuadre_launcher.sh`
- a Polybar module entry in `desktop/polybar/config.ini`

The known launcher command is:

```bash
/home/cpcompany/cuadre-app/.venv/bin/python -m cuadre
```

The integration design discussed was:
- Kiosk deployment installs Cuadre if it is not already present.
- The installer should clone the separate Cuadre repository to `/home/cpcompany/cuadre-app`, create its virtual environment and install it.
- Existing Cuadre installations must be left untouched. Do not pull, reinstall, overwrite, or replace an existing working Cuadre source tree as part of kiosk deployment.
- Cuadre's own updater is responsible for Cuadre application updates.
- Do not copy Cuadre source, its virtual environment, or its updates into the kiosk repository/export.
- Use `appctl.sh` for the Polybar launcher to prevent multiple instances; do not modify `appctl.sh`.

The above is the agreed integration direction from prior discussions. Verify the current `install_cuadre.sh`, manifest and Polybar configuration before making changes.

## 8. GitHub repository plan

### Confirmed direction

- The future kiosk repository name is `cp-transfer/debian-kiosk`.
- The repository should represent the `/opt/kiosk` project.
- The user has explicitly chosen GitHub as the source of truth for every project-managed file's content.
- The first step is to establish the repository and prove that its contents and tracked file modes are reliable.
- The current `/opt/kiosk` directory was reported as **not** a Git repository.
- On 2026-12-29, the connected GitHub repository search found no `cp-transfer/debian-kiosk` repository. `cp-transfer/cuadre-app` exists separately and is public. Do not claim the kiosk repository has been created.

### Agreed depth of change

The initial GitHub migration is not permission to redesign the kiosk.

The intended scope is to preserve the existing project structure and make it reliably version-controlled first. The proposed repository root is `/opt/kiosk`, retaining the existing directories and scripts unless the audit demonstrates a concrete reason for a change.

The source-to-destination deployment model remains the known baseline: files under `desktop/` are copied into the appropriate user configuration locations. Do not replace this with a symlink-based architecture or restructure everything without a verified requirement and explicit approval.

The USB export workflow can be retired or repurposed after the GitHub workflow is proven. Do not remove it before the replacement has been validated.

### Repository reliability checks required before migration is considered complete

1. Create/confirm the repository under the correct owner/name and confirm its visibility/access setting with the user.
2. Compare the local `/opt/kiosk` tree against the files that are intended to be project-managed.
3. Audit for secrets, machine-specific data, generated logs, temporary files and other material that should not be committed.
4. Check all shell scripts' executable bits in Git and ensure required scripts are committed with the correct mode.
5. Check that the full directory structure and all required assets are present.
6. Confirm the repository can be cloned cleanly onto a test machine and that the resulting files match the source.
7. Verify the deployment scripts and manifest from the Git checkout, not from an old USB copy.
8. Test an upgrade on a machine with an existing installation before relying on the new workflow for a fresh install, as the user explicitly requested.
9. Test a fresh install after the upgrade path has been validated.
10. Keep a clear commit history and use reviewed, intentional changes. Do not silently replace known-good files.

These are verification requirements derived from the user's stated reliability goal and previous USB failures. They do not authorize unrelated refactoring.

### Items to inspect before the first commit

- `bootstrap/bootstrapv1.sh`
- `tools/export.sh`
- `tools/deploy.sh` (compare the uploaded copy with the live source)
- `tools/manifest.list`
- `VERSION`
- all files under `installers/`
- all shell scripts under `desktop/`, `printer/`, and `tools/`
- Remmina profiles/preferences and Firefox files for secrets or machine-specific values
- `.gitignore` if present, and any other hidden files
- executable mode of every script that is invoked directly

The empty `desktop/remmina/plugins/` directory and missing `desktop/openbox/start-desktop.sh` require explicit resolution based on evidence.

## 9. Current status and known open issues

As of the available project context on 2026-12-29:

### Known
- `/opt/kiosk` is the current project source directory and is not yet a Git repository.
- The intended GitHub repository `cp-transfer/debian-kiosk` was not found in the connected account search.
- The current source inventory has been provided by the user.
- `deploy.sh` was uploaded and directly inspected.
- The source inventory and uploaded `deploy.sh` disagree about `desktop/openbox/start-desktop.sh`.
- `desktop/remmina/plugins/` is empty in the inventory.
- USB copying has caused an executable-permission failure and a fresh-install missing-file failure.
- Cuadre integration is intended to remain separate from the kiosk repository's source/update lifecycle.
- `appctl.sh` is protected and must not be changed.

### Not yet verified from current source
- Exact contents and behaviour of `bootstrap/bootstrapv1.sh`.
- Exact contents and behaviour of `tools/export.sh`.
- Exact current contents of `tools/manifest.list`.
- Whether the uploaded `deploy.sh` is identical to the current machine version.
- Current Git working-tree state (there is no current kiosk Git repository to inspect yet).
- Which source files contain machine-specific settings or secrets.
- Which scripts are executable in the actual `/opt/kiosk` filesystem.
- Whether the empty Remmina plugins directory is needed.
- Whether `start-desktop.sh` is obsolete, missing, or generated elsewhere.
- Whether the current deploy script still reboots at the end.
- Whether the existing USB export/deployment process is fully reproducible.

Do not convert any of these unknowns into facts.

## 10. Required working method for future AI assistants

For every task:

1. Restate the exact objective briefly and identify the relevant component.
2. Inspect the current GitHub repository and the relevant file(s) first, once the repository exists. Use the current branch/commit as the baseline.
3. If a user provides a local file or terminal output, compare it with GitHub where applicable. State which version is being examined.
4. Before changing a file, inspect its full relevant content and its callers/dependencies. For scripts, inspect the scripts that invoke them and the files they deploy.
5. Identify the smallest change that addresses the verified requirement. Do not bundle unrelated cleanup.
6. Preserve existing interfaces, paths, command names, module placement and behaviour unless the task explicitly changes them.
7. For shell scripts, check syntax (`bash -n` where appropriate), permissions, and relevant runtime assumptions. Do not treat syntax validation as proof of successful deployment.
8. For deployment changes, check both upgrade and fresh-install implications. Test the upgrade path first when the user requests it.
9. Give exact commands in the correct execution context. In particular, `deploy.sh` is designed to run as `cpcompany`, not with `sudo`.
10. Report what was inspected, what was changed, what remains unverified, and the exact next action. Never claim a physical printer, store machine, or deployment was tested unless it actually was.

### Communication and code conventions

- Be direct and exact. Avoid generic progress narration and unsupported claims.
- Give complete corrected scripts when the user asks for a script, rather than scattered fragments.
- Use English for code identifiers, comments and technical documentation.
- Preserve Spanish user-facing text where it already exists or is required by the application.
- Do not ask the user to repeat information already present in the project context.
- Ask one focused clarification only when a decision is genuinely necessary.
- Do not make changes on GitHub or the user's machine without explicit instruction for that action.

## 11. Immediate first phase

The first phase is **GitHub establishment and source verification**, not a broad redesign.

1. Obtain/inspect the complete current `/opt/kiosk` source on the development machine.
2. Inspect the full current `bootstrapv1.sh`, `export.sh`, `deploy.sh`, `manifest.list`, `VERSION`, and installers.
3. Reconcile the missing `start-desktop.sh` validation against the real Openbox startup chain.
4. Audit all files for secrets, machine-specific content and generated data.
5. Create `cp-transfer/debian-kiosk` and establish the initial repository from the verified project source, preserving executable modes.
6. Clone it into a clean location and compare the clone with the intended source.
7. Only after this source is reliable, define and implement the Git-based install/update path with the smallest necessary changes.
8. Validate an upgrade on an existing kiosk before using the workflow for a fresh installation.

**Do not proceed to redesign bootstrap/deploy/update scripts until the source audit and repository baseline are established.**

---

## 12. Evidence and confidence notes

This document combines:
- User-stated requirements and decisions from the Debian kiosk project conversations (September–December 2026).
- The `/opt/kiosk` tree inventory supplied by the user on 2026-12-29.
- Direct inspection of the uploaded `deploy.sh` file (442 lines, uploaded 2026-12-28).
- A connected GitHub repository search on 2026-12-29, which found `cp-transfer/cuadre-app` but did not find `cp-transfer/debian-kiosk`.

Conversation summaries are not a substitute for inspecting the live source. In particular, the current `bootstrapv1.sh`, `export.sh`, `manifest.list`, and all other source files still need to be read from the actual project before implementation decisions are made.
