# DeployR Companion Changelog

Brief project updates; each category's changelog has more detail.

## 2027-01-01

- **Applications can be selected in bulk.** Added **Select All** and **Select all with Updates
  available** buttons to the Applications page. The updates-only action selects only cards whose
  latest checked version is newer than the version in DeployR.
- **Filtered content can be selected in bulk.** Added **Select all showing tags** and
  **Select all showing versions** to Bulk edit content. Each action selects only the matching
  row type for items in the current search and type filter, preventing invalid mixed
  item-tag/version status operations.
- **Reporting has its own navigation section.** Deployment analysis and OSD history are now
  grouped under Reporting, separate from live server diagnostics.
- **Guided DeployR server setup is available.** A new page under 2Pint Software plans and
  executes the full 2PXE, iPXE Web Service, StifleR, and DeployR stack. It validates signed MSI
  packages, detects completed prerequisites, uses SQLite for DeployR, excludes IIS and the
  legacy iPXE-files archive, stops at reboot checkpoints, and resumes after restart.
- **Setup readiness labels are clear and avoid false reboot warnings.** Stages show **Installed**
  or **Needs install**, PowerShell 7.6+ display names are detected correctly, and unrelated
  pending file renames no longer block setup. Only explicit Windows servicing state or a saved
  Companion reboot checkpoint requires a restart. The setup banner names the exact reboot reason.
- **Setup stages can run individually and required software can download automatically.** Each
  dependency-ready setup row has an **Install** button. A separate **Download official software**
  action retrieves the latest stable 2PXE, iPXE Web Service, StifleR, and DeployR release bundles,
  verifies published checksums and MSI signatures, extracts them, and refreshes package validation.
- **Setup logs now show version transitions.** Each install records the detected version before and
  after the stage, and readiness checks no longer emit unrelated ServerManager compatibility
  warnings into SQL or other stage logs.

## 2026-12-31

- **Boot-image freshness is visible before regeneration.** The x64 boot images page reads
  DeployR's `lastGeneratedDate`, compares it with the local DeployR build date and the latest
  modification date from the boot image and assigned content versions, and recommends
  regeneration when the image is stale. Assigned content references include their last modified
  date, details use a compact layout, and the regeneration review uses an aligned table with
  separators. Companion never regenerates automatically.
- **Open a boot-image generation log in DeployR Log Viewer.** On the selected local DeployR
  server, Companion resolves the configured content location and opens
  `Logs\<boot-image-guid>.log` for the selected image.
- **Product update logs are easier to follow.** During an upgrade, Companion can launch the
  current MSI log in DeployR Log Viewer. **Open logs in Explorer** remains available for the
  complete run folder.
- **HP WinPE driver packs accept Windows Overlay Filter compression.** WOF-compressed files are
  reparse points but not links; preparation now allows them while continuing to reject symbolic
  links and junctions.

## 2026-12-26

- **Follow your deployments in the new OSD history page.** Companion saves the logs of finished
  deployments and shows how many succeeded or failed, with the run time, downloads, and who started
  each one. Limit the history by months or size in Settings. See
  [OSD history](./CompanionApp/Readme.md#osd-history).
- **Retry a 2Pint Software installer that failed.** Companion names the programs that were using its
  files, then continues with only what is still missing. See
  [2Pint Software updates](./CompanionApp/Readme.md#2pint-software-updates).
- **Lenovo WinPE driver packs.** Companion combines a built-in list of official packs for recent
  ThinkPad, ThinkCentre, and ThinkStation models into one driver pack. Published packs of every
  manufacturer now get a description and tags. See
  [WinPE driver packs](./CompanionApp/Readme.md#winpe-driver-packs).
- **Step definition imports are confirmed.** Companion reads the imported items back from the server
  and lists them, or warns about the ones it could not confirm.
- **Fixed negative or wrong run times in Deployment analysis** when Windows PE starts with a wrong
  clock that is set back during the deployment.
- **Fixed unreadable characters in error details** when the PowerShell worker stops: color codes are
  removed and accented letters are shown correctly.

## 2026-12-24

- **Find unused content on the Content items page.** A read-only scan shows which content items no
  task sequence, step definition, boot image, or other content refers to, how much space they use,
  and which ones DeployR could still choose by tag or driver model. See
  [Content items and boot images](./CompanionApp/Readme.md#content-items-and-boot-images).
- **Edit `Bootstrap.json` from the x64 boot images page** when Companion runs on the DeployR
  server. The editor lists the documented DeployR variables, accepts your own, backs up the
  previous file, and offers to regenerate the boot images. See
  [Edit Bootstrap.json](./CompanionApp/Readme.md#edit-bootstrapjson).
- **Create custom step definitions in the new Step builder.** Define the options, generate the
  PowerShell script that reads them, and import the step into DeployR after a syntax check and
  review. See [Step builder](./CompanionApp/Readme.md#step-builder).

## 2026-12-22

- **Deployment analysis is available for archived task-sequence runs.** Companion analyzes
  `DeployR-StepResults.json`, `DeployR-DownloadStats.json`, and `DeployR.log` from folders or ZIPs,
  then reports outcomes, steps, downloads, restarts, clock corrections, warnings, and source log
  files.
- **Export unpublished custom step definitions for contribution.** The connected Custom step
  definitions page can select items absent from the community catalog and prepare a reviewed
  source-folder/JSON export for the repository.
- **Refresh task-sequence references after step-definition imports.** Companion scans current task
  sequences for a replaced step, preserves user-configured settings, and updates matching steps
  only after review and backup.
- **Product update status distinguishes incomplete online checks.** Home and Product updates show
  a retryable warning instead of claiming all products are current when a release check fails.

## 2026-12-20

- **Step-definition catalog publishing is automated.** Added catalog generation, publication-date
  preparation, validation, contribution guidance, and workflows for reviewing community
  step-definition additions.
- **Recently added step definitions are identified in the UI.** Catalog entries can show a `NEW`
  badge and are sorted consistently by publication date and name.

## 2026-12-19

- **Added local-server troubleshooting pages** for prerequisites, databases and certificates,
  boot images and content, PlatformR status, and event logs. Checks are read-only and can be
  exported as a report.
- **Expanded server backup.** Detect the DeployR, StifleR, SQL History, iPXE, and 2PXE data that
  can be backed up; allow verified selections; and report partial or failed backup work explicitly.
- **Expanded the Applications catalog** with additional official Git, Chrome, Brave, LibreOffice,
  PowerToys, Remote Desktop Manager, WinDirStat, Obsidian, and related application packages.
- **Added content-type filtering** for server content and bulk editing.
- **Added contextual Help** throughout the app, including offline page guidance, official
  documentation links, and focused information buttons.

## 2026-12-18

- **Bulk-edit content metadata.** Group content items and versions, select tag/status changes,
  review all targets, and apply changes with stale-state and permission checks.
- **Create WinGet application content.** Search WinGet, select an architecture, prepare a
  validated installer, and publish it to DeployR.
- **Office publishing uses the DeployR API** rather than requiring StifleR Dashboard upload
  credentials.
- **Product and connection checks run more safely in the background.** Local/remote profiles and
  unavailable storage paths are identified explicitly without changing an active foreground task.
- **Build output is reproducible from the fixed `win-x64` test folder**, and release builds can
  retain the test build while producing a versioned ZIP.

## 2026-12-17

- **The app shows its version and tells you when a newer release is on GitHub.**
  - The title bar always shows the running version (for example `v1.0.2612.1710`); its tooltip shows
    the build time and commit.
  - On every launch, Companion checks the latest
    [GitHub release](https://github.com/gwblok/DeployRCompanion/releases). When it is newer, Home shows a
    notice with links to the ZIP and release notes. Companion never downloads or installs updates
    itself. The check appears in the PowerShell window's live console.
  - Scheduled Tasks and Home warn when a saved task's automation runner is missing or out of date,
    so it can be saved again and verified.
  - To publish a release, run the **Release DeployR Companion** GitHub Actions workflow from the
    repository's Actions tab. It runs the tests, builds the ZIP on GitHub, and creates the release,
    with no local GitHub CLI needed. `Build-WinUI.ps1 -Publish` does the same from your own machine
    with the GitHub CLI. See
    [Build the app](./CompanionApp/Readme.md#build-the-app).
- **Security: the app runs as administrator, and its settings and data are protected.**
  A deep security review found that standard users could change files in
  `%ProgramData%\DeployRCompanion`, including the settings, the downloaded DeployR client and
  installers, which the app then used with administrator rights.
  - The app always starts elevated (UAC prompt) and refuses to start without elevation.
  - Settings are stored in the registry, `HKLM\SOFTWARE\2Pint Community\DeployRCompanion`, readable
    and writable only by SYSTEM and Administrators.
  - `%ProgramData%\DeployRCompanion` is locked so only SYSTEM and Administrators can change it, and
    users can still read it. An existing folder is checked once first: links, hard links, and items
    owned by or writable by non-administrators stop the lockdown and are listed with `takeown`/`icacls`
    repair steps.
  - The Office `setup.exe` extracted by the Office Deployment Tool must carry a valid Microsoft
    signature before it runs or is published.
  - Automation and product-update lock files can only be opened by SYSTEM and Administrators.
  See [Administrator rights and protected data](./CompanionApp/Readme.md#administrator-rights-and-protected-data).
- **Bug fixes from the same review:**
  - Step-definition content folders with several files now download every file.
  - Precompressed content updates upload only the exported WIM.
  - The StifleR uploaded-build check no longer fails on unusual version text, and the StifleR page
    no longer reports a successful publish as failed when the status refresh afterwards fails.
  - Adding a tag that differs only by case no longer creates a duplicate.
  - The Applications page no longer leaves cards on "Checking..." when one item cannot be read.
  - A worker that does not stop no longer hides a backup's result.
  - StifleR database paths that use environment variables are expanded, built-in SQL service accounts
    such as LocalSystem are mapped correctly, and a failed full backup removes its partial database copy.
  - Server transfer flags selected items that share a type and name for review before importing.
  - Installer cleanup keeps the installed version. A failed upgrade that installed nothing removes its
    staging folder, and an unreadable ZIP is skipped in favor of the next readable one.
  - HP WinPE release dates without leading zeros are parsed, and the Panasonic pack version comes
    from the selected ZIP link instead of unrelated page text.
  - Scheduled Tasks: unreadable jobs or reports are skipped with warnings; report saves retry briefly;
    runs left unfinished for more than two hours are marked **Interrupted** by the job's next run and
    then pruned normally; scheduled runs wait up to 30 minutes for another job; worker output is
    logged once; failed task replacements or registrations are rolled back; and page refreshes no longer
    overlap.
  - Scheduled tasks saved before version handling was added keep their SYSTEM verification and run
    history until edited, as documented, instead of requiring verification again.
  - Tags and other text that look like a date and time, such as `2026-12-17T08:30:00Z`, are saved
    exactly as typed with PowerShell 7.5 or later, instead of being reformatted as a local date.
  - The Applications page compares an app against uploads for the selected architecture and language,
    plus older untagged uploads. Switching from x64 to arm64, for example, no longer reports
    "already at" the x64 build and skips the upload.
  - The PowerShell window adds only new lines instead of redrawing up to 3,000 lines on each update,
    and it does not redraw the Live tab while Examples is open.
- The native **WinPE driver packs** page now shows which HP, Dell, and Panasonic WinPE driver
  packs are already on the connected DeployR server, before you download or prepare anything. Each
  card shows the uploaded pack version, content version, status, last update, and older versions.
  The check is read-only, runs when you open the page, connect, refresh, or publish, and appears in
  the PowerShell window. After preparation, the summary says whether that version is already
  uploaded. See [WinPE driver packs](./CompanionApp/Readme.md#winpe-driver-packs).

## 2026-12-16

- Added a live PowerShell console to the app. The top-bar **PowerShell** button now opens one
  pop-out window, **DeployR Companion - PowerShell**, with an **Examples** tab (the per-section
  examples that used to be a side panel) and a **Live** tab that shows the real PowerShell commands
  the worker runs for step-definition downloads and imports, server inventory and content-edit
  reads, application, Office and StifleR uploads, transfer, WinPE driver packs and backup, so
  people can learn the DeployR cmdlets while using the GUI. The window follows the app theme, shows
  its own notifications, and opens on **Live** once commands have run. Passcodes
  are never shown (a `Read-Host` prompt is used instead), and **Copy as script** / **Save as .ps1**
  turn the session into a runnable script. See
  [PowerShell window](./CompanionApp/Readme.md#powershell-window-examples-and-live-console).
- Added ZIP-based upgrades of DeployR and StifleR Server to the native **Product updates** page.
  Companion scans `%ProgramData%\DeployRCompanion\ProductZips` and copies newer ZIPs from your
  Downloads folder into it. A ZIP that is newer than the installed product and at least as new as
  the online release is offered and installed with the same signature and version checks as an
  online release. See [2Pint Software updates](./CompanionApp/Readme.md#2pint-software-updates).
- Added cleanup of old installers that keeps the two newest versions of each product: a previewed
  **Clean up old installers...** action, plus an automatic cleanup after a fully successful upgrade.
- Added a **Server transfer** workflow that exports and imports selected DeployR content, step
  definitions, and task sequences, including dependency discovery and stale-state checks.
- Added server backups with selectable DeployR content and database components, safe temporary
  files, and explicit failures for missing or unreadable sources.
- Fixed a bug sweep across the app: installs are now verified when Windows registers a three-part
  version for a four-part MSI; a request timeout fails only that item instead of cancelling a whole
  scheduled run or screen refresh; a failed download extraction can no longer make cleanup delete a
  good older version; a failed post-upgrade re-check no longer hides the upgrade result; Cancel no
  longer discards a session after the operation finished; copied PowerShell examples escape
  typographic quotes; list rows now read their names (not internal type names) to screen readers;
  and several unguarded version parses, ZIP and temp-folder edge cases were
  hardened.

## 2026-12-15

- Added native WinPE driver-pack preparation and publishing for HP, Dell, and Panasonic.
  Companion selects the manufacturer/model source, validates the official archive, stages the
  pack, and publishes it as tagged DeployR content without rebuilding boot images.

## 2026-12-14

- Added Scheduled Tasks for application maintenance, with retained job history, Windows Task
  Scheduler integration, explicit SYSTEM verification, activity logs, and retry/overlap handling.
- Added the Product updates page for local 2Pint Software version discovery and reviewed DeployR,
  StifleR, and component upgrades.
- Added StifleR Client application preparation and publishing, including validated client
  settings and a generated installation package.
- Added a Home page with local/remote server status, product-update summaries, recent automation,
  and direct navigation to common work.

## 2026-12-13

- Renamed and rebranded the project as **DeployR Companion** across the WinUI app, repository
  sources, launchers, worker, tests, and build workflow.
- Added native application and Office content workflows: prepare verified installers, compare
  uploaded builds, append or replace content versions after review, and retain tags and language or
  architecture metadata.

## 2026-12-11

- Added the first native WinUI Companion app with server connection, custom step-definition and
  content inventories, version details, activation, and bulk tag/status editing.
- Added server-local profile detection from the DeployR machine registry, plus persistent settings
  and protected passcodes.

## 2026-12-12

- Added the portable WinUI release structure and build script used for self-contained `win-x64`
  test and release output.

## 2026-12-10

- Added custom step definitions and import guidance: [StepDefinitions changelog](./StepDefinitions/CHANGELOG.md).
- Created placeholders for [task sequences](./TaskSequences/CHANGELOG.md),
  [applications](./Applications/CHANGELOG.md), and [scripts](./Scripts/CHANGELOG.md).
