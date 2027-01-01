<!-- =============================================================================
EH3D-IOS-CONTROL
Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/EH3D_BANNER.svg" alt="EH3D-IOS-CONTROL banner" width="100%">
</p>

# 🍎 EH3D-IOS-CONTROL

<p align="center">🇺🇸 <b>English</b> | <a href="README_spa.md">🇪🇸 Español</a> | <a href="README_fra.md">🇫🇷 Français</a> | <a href="README_ita.md">🇮🇹 Italiano</a> | <a href="README_deu.md">🇩🇪 Deutsch</a> | <a href="README_zho.md">🇨🇳 中文</a> | <a href="README_jpn.md">🇯🇵 日本語</a> | <a href="README_por.md">🇵🇹 Português</a></p>

### The iPhone app of the EH3D programs: it follows the Bungard machines of the workshop in real time through EH3D-SERVER, stops them, shows the job in 2D and 3D and shows the camera of the drill head

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Stack-Swift%20%2B%20SwiftUI-F05138.svg" alt="Swift, SwiftUI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Version-0.3.6-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**Honesty check - what actually runs today:** the rules of the app (reading what EH3D-SERVER says about the machines, jobs and drill head, the position of the head from the steps done, the 2D and isometric geometry, the languages, the address checks and the keeping of the session) are written and tested on a computer. The screens are written for iPhone in the Forge theme of the EH3D programs, but **the app has not been run on a iPhone against a real server**, the emergency stop has never stopped a real machine and the camera has never shown a real board.

**Version 0.3.6 has not been compiled or tried on an iPhone: only the Python checks of the repository were run.**

---

> **Safety and security status:** this app is not a safety system and does not replace the emergency stop of the machine. Its stop cancels the running job through the server, which stops the machine and switches the drivers off; it needs the network and the server to be working. Any signed-in user can stop a machine, also one who can only view (the app calls a stop confirmed only when the server says so), and no job is started from the phone; the password is sent only to a local-network address or over https, and a session is kept sealed on the phone.


## 📋 At a glance

| | |
|---|---|
| Version | `0.3.6` |
| Maturity | Scaffolding |
| Tests | 724 test methods in the Swift package, counted in the source (not compiled or run for this version) |
| Stack | Swift, SwiftUI |
| On real hardware | Not yet: the app has not been run on a iPhone, against a real server or with a machine; the first thing to try is signing in to the EH3D-SERVER of the workshop. |

**Jump to:** [Overview](#-overview) · [Architecture](#-architecture) · [Quick start](#-quick-start) · [Testing](#-testing) · [Structure](#-repository-structure) · [Related](#-related-projects)

## 🚦 Project status

Each line is one part of this repository and the light says how far it is today. It is written from what the repository can show (tests, builds, runs), not from what is planned.

🟢 Done and verified · 🟡 Works, with known limits · 🟠 Partly done or not verified yet · 🔴 Not done or not working

| Area | State | What it means here |
|---|---|---|
| Software | 🟠 | The screens and the rules of the app are written for iPhone; the rules build and are tested without a phone. |
| Tests | 🟠 | Written but not run for this version; they are tests of the Swift package: what the server says about the fleet, the jobs and the head, the position of the head, the 2D and isometric geometry, the languages and the address and version checks. |
| Monitoring | 🟠 | Each machine of the workshop with its state, its job, the progress, the steps done and the time left, read from the server every second and a half, or at once when a live event of the server says that something changed (every three seconds while both streams of events are up); a notice when a machine waits for the operator or stops. Written, not run against a real server. |
| Connection | 🟠 | The login is renewed by itself in the last quarter of its life, the open logins can be listed and closed, the refusals of the server are told in eight languages from the same table as Studio, and the time-out, the retries and an optional search for the server on the local network (off by default) are settings. Written and tested against a simulated server; not run against a real one or on an iPhone. |
| Emergency stop | 🟠 | A red button that asks twice and cancels the running job through the server (one machine, or all of them). Any signed-in user, also one who can only view. It has never stopped a real machine and does not replace its physical stop. |
| Preparing jobs | 🟠 | Choose drilling, routing, both or a G-code program and the file from the phone; the tools of the file with their count (and diameter when the file declares it), tools switched off, start at one tool; pause, cancel and continue a stopped job (any kind) from where it stopped, with the file kept by the server; read the switch of the `$` lines of GRBL of the machine. The server has no list of files, so the file is sent from the phone. A job is sent held: this app never starts, resumes or confirms it; that is done in EH3D-STUDIO or on the panel of the machine. Written, never run against a real server or machine. |
| 2D and 3D viewer | 🟠 | The board, the holes (a ring until drilled), the paths (dim until cut) and the head, in 2D and in an isometric view that turns with a finger; the place of the head is an estimate from the steps done. Tested as geometry, never seen on a phone. |
| Camera of the head | 🟠 | The camera of the drill head (EH3D-NODE-BUNGARD-AUX) as MJPEG through the server, its turns, temperature and protect output, and one measure of the table with the laser. Written, never run with a real node. |
| Updates | 🟠 | It looks at the newest release of this project on GitHub and says so with a link; an iPhone app cannot update itself outside the App Store, so the new version is installed from the release as the person chooses. |
| Machines of the plugins | 🟠 | The home page lists the laser, pick-and-place, board, CNC, Gerber, CAM, 3D printer, vision and CAD machines of the server with a SIMULATOR ONLY badge (nothing is shown as proven on hardware), their interlocks in red, an emergency stop with one touch and no question, the release of a latch for administrators only (asked twice), the queue of each machine (a job shows a short code of its hash with a badge - not authorized, authorized or expired; an operator can cancel it, but the phone never authorizes or starts it: that is done in EH3D-STUDIO or on the panel of the machine), the temperature limits of a printer and, for an administrator, the switches of the server that are off by default. Written and tested against a simulated server; never run on an iPhone or with a real machine. |
| Settings of the server | 🟠 | A page in More draws every setting and switch of the server from its contract (185 keys in 18 groups; read from the server and, when that cannot be read, from the copy kept in the app, read-only): label, help and warning in eight languages, the value in force, the default with a button to restore it, whether a change applies at once or needs a restart, and the control of its type. Any other login (viewer, operator) reads the light view of the values in force (`GET /settings/values`, with an ETag so an unchanged page costs a few bytes) with the labels of the copy, read-only, and is told when the list of settings of the server is not the copy of the app; a key the server keeps back is marked as such. An administrator changes the 46 keys the server changes while it runs (and `network_open`, which waits for a restart) and is asked a second time for a risky one; the other 138 are shown with the note that they are set in server.cfg; a secret is never shown. Written and tested against a simulated server; never run against a real one. 11 of those set in server.cfg (how long lists are kept, how often something is asked, the tasks, the health warning levels and the log lines of the support bundle) can be written by the server from this page while its `settings_write` is on: they wait for a restart, and the page says which are waiting. 34 further limits (sizes, counts and times, such as the largest body or the most tasks) can only be lowered: the page accepts a value from the minimum of the range up to the lower of the value in force and the one waiting, says that raising it is done in `server.cfg`, and does not offer the default when it is higher; the refusal `setting_not_stricter` (`422`) has its sentence in eight languages. |
| Pick-and-place nodes | 🟠 | The home page lists the feeder and head nodes of the pick-and-place machines that the server keeps, kind, address and machine, ready (green) or not (red) as the server counts it, the health it reports, the last error of its poll and the numbers it said last; the token is never read or shown, and the nodes are registered and changed in EH3D-STUDIO; on a head that says its nozzles are not confirmed as parked, an operator can confirm it after looking at the head and typing the password again. Written and tested against a simulated server; never run against a real feeder, head or server. |
| 3D printers | 🟠 | The home page lists, read only, the 3D printers the server watches: health, state, temperatures, progress, time left, layer and alerts; what a printer did not say is shown as unknown, never as zero, nothing is shown while the server has the list switched off, and nothing can be sent to a printer (the access code is never read). Written and tested against simulated answers; never run against a real printer, server or phone. |
| Project attachments | 🟠 | In More, an `.eh3d` file kept on the phone is chosen and its attachments are listed: text and pictures are shown inside the app, anything else can only be saved as a copy, and a program, a script, a page, an archive or an unknown file asks first. HTML and SVG are never drawn, nothing is run, a link is only written out, a content that does not match its SHA-256 is refused and the server is not used. Limits: 60000 entries, 1 MiB of text shown, 32 MiB of picture, 256 MiB of copy. Written and tested without a phone; never tried on one. |
| Real use | 🔴 | Not yet: the app has not been run on a iPhone, against a real server or with a machine; the first thing to try is signing in to the EH3D-SERVER of the workshop. |
| Documentation | 🟡 | README in eight languages, the help of the app in 8 languages and the notes of the server API it uses. |

## 🎯 Overview

* Each machine of the workshop with its state, its job, the progress, the steps done and the time left, read from the server every second and a half, or at once when a live event of the server says that something changed (every three seconds while both streams of events are up); a notice when a machine waits for the operator or stops. Written, not run against a real server.
* A red button that asks twice and cancels the running job through the server (one machine, or all of them). Any signed-in user, also one who can only view. It has never stopped a real machine and does not replace its physical stop.
* No job is started from the phone, neither from its page, nor from Prepare, nor from the queue of a machine (CNC, laser, 3D printer and the others): it waits until a person starts it in EH3D-STUDIO or on the panel of the machine. The server decides in the end; the stop, the pause and the cancel stay on the phone.
* Before a job is sent, a summary shows what it does, how long it takes, how far each axis goes (the dry run of the exact plan the server made) and what looks wrong, with Send held and Cancel; a setting turns it off (on by default). Written, never run against a real server.
* The connection is told honestly: connected, data that is getting old (with its age), no connection after two failures in a row, or an address that answers another service, with a button to try again; pressing the stop without a connection warns that the order may not arrive and to use the physical stop of the machine, and after a stop the app says whether the machine confirmed it. Written, never run against a real server.
* Choose drilling, routing, both or a G-code program and the file from the phone; the tools of the file with their count (and diameter when the file declares it), tools switched off, start at one tool; pause, cancel and continue a stopped job (any kind) from where it stopped, with the file kept by the server; read the switch of the `$` lines of GRBL of the machine. The server has no list of files, so the file is sent from the phone. A job is sent held: this app never starts, resumes or confirms it; that is done in EH3D-STUDIO or on the panel of the machine. Written, never run against a real server or machine. A drilling file that does not declare how its numbers are written is not guessed: choose its number format on its card (kept on the phone); a refusal says what to choose.
* **Holding a drilling or routing job, and the radius of the cutter:** Pause also holds a drilling or routing job, which goes on to the end of its hole or path and waits with the head clear; Resume, pressed in EH3D-STUDIO or on the panel of the machine, lets it go on, and with the spindle stopped it asks twice, never both with one tap. A routing job says when its paths are moved by the radius of the cutter and warns when they are used as sent. Tested against a simulated server only; not tried on a machine.
* The board, the holes (a ring until drilled), the paths (dim until cut) and the head, in 2D and in an isometric view that turns with a finger; the place of the head is an estimate from the steps done. Tested as geometry, never seen on a phone.
* The camera of the drill head (EH3D-NODE-BUNGARD-AUX) as MJPEG through the server, its turns, temperature and protect output, and one measure of the table with the laser. Written, never run with a real node.
* It looks at the newest release of this project on GitHub and says so with a link; an iPhone app cannot update itself outside the App Store, so the new version is installed from the release as the person chooses.
* A page in More draws every setting and switch of the server from its contract (185 keys in 18 groups; read from the server and, when that cannot be read, from the copy kept in the app, read-only): label, help and warning in eight languages, the value in force, the default with a button to restore it, whether a change applies at once or needs a restart, and the control of its type. An administrator changes the 46 keys the server changes while it runs (and `network_open`, which waits for a restart) and is asked a second time for a risky one; the other 138 are shown with the note that they are set in server.cfg; a secret is never shown. Written and tested against a simulated server; never run against a real one. 11 of those set in server.cfg (how long lists are kept, how often something is asked, the tasks, the health warning levels and the log lines of the support bundle) can be written by the server from this page while its `settings_write` is on: they wait for a restart, and the page says which are waiting. 34 further limits (sizes, counts and times, such as the largest body or the most tasks) can only be lowered: the page accepts a value from the minimum of the range up to the lower of the value in force and the one waiting, says that raising it is done in `server.cfg`, and does not offer the default when it is higher; the refusal `setting_not_stricter` (`422`) has its sentence in eight languages.
* A G-code file chosen on the phone can be sent to a 3D printer of the server: the server checks it and keeps it in the queue, held, until a person starts it in EH3D-STUDIO or on the panel of the machine. Not offered for a machine that starts its queue by itself. Written against a simulated server.
* A program file chosen on the phone can be sent to a CNC or laser machine while the server offers it (off by default): it stays held and no phone can authorize or start it.
* A laser job that runs or is held can be adjusted from the phone, while the server has the adjustment on (off by default, in `server.cfg` only), with the same limits as EH3D-STUDIO: whole percents of the planned power and speed, from 10 % to 200 % and inside the bounds the server gives (more power or a slower head are allowed inside them). Written, never run with a real laser.
* The home page lists the feeder and head nodes of the pick-and-place machines that the server keeps, kind, address and machine, ready (green) or not (red) as the server counts it, the health it reports, the last error of its poll and the numbers it said last; the token is never read or shown, and the nodes are registered and changed in EH3D-STUDIO; on a head that says its nozzles are not confirmed as parked, an operator can confirm it after looking at the head and typing the password again. Written and tested against a simulated server; never run against a real feeder, head or server.
* Project revisions (withdraw and restore, for the owner of the project or an administrator, asked first; no file is deleted), the pick-and-place processes and laser material tests the server keeps (read only), the paste dispenser and actuators of a head node (stopping and switching off are immediate; switching an output on, a pulse, a priming or the check of the head ask for the password every time, and the server refuses them to a phone unless its switch `pnp_head_phone_outputs`, off by default, is on) and the `.3mf` files of a Bambu Lab printer read over the network (list and save a copy; nothing is uploaded, deleted or printed). Tested against simulated answers only, never on a phone, a server, a head or a printer.
* The firmware updates of the drilling nodes, for an administrator while the server has them on: see the registered nodes, ask one which version it runs, choose the image and the signature of a published release, have the server check them and confirm that very image with the password (and the two-step code) typed again, behind the phone's lock. The node restarts. A node reached over HTTPS has its certificate fingerprint compared and confirmed first, and one that shows another certificate is warned about and never accepted. Nodes are registered and revoked in EH3D-STUDIO. Needs a server that asks for the password on this action. Written and tested against simulated answers only, never run with a real node, server or phone. (iPhone app not compiled.)
* The results of the production lots, read only: for the projects kept on the server, each lot with its units, those not passed and its issues. Needs a server with the fabrication API; the phone imports and changes nothing. (iPhone app not compiled.)
* The home page lists, read only, the 3D printers the server watches: health, state, temperatures, progress, time left, layer and alerts; what a printer did not say is shown as unknown, never as zero, nothing is shown while the server has the list switched off, and nothing can be sent to a printer (the access code is never read). Written and tested against simulated answers; never run against a real printer, server or phone.
* Each printer of the home page also shows, read only, what it says in plain words (a short sentence with how urgent it is and each alert explained) and how its last prints went, in the language of the app. The words come from the server, which only turns what the printers said into words; the phone reads them aloud with its own voice only when the person asks, plays no sound by itself, and sends nothing to a printer. A server that does not have them yet shows nothing. Written, never run with a real printer.
* In More, an `.eh3d` file kept on the phone is chosen and its attachments are listed: text and pictures are shown inside the app, anything else can only be saved as a copy, and a program, a script, a page, an archive or an unknown file asks first. HTML and SVG are never drawn, nothing is run, a link is only written out, a content that does not match its SHA-256 is refused and the server is not used. Limits: 60000 entries, 1 MiB of text shown, 32 MiB of picture, 256 MiB of copy. Written and tested without a phone; never tried on one.
* *More* > *Notices* lists what happened to the jobs, in the language of the app, and marks them as read; the main screen lists the firmware version of each feeder, head and drill head node against the version the server expects (it offers no update). Both need a server that has them.
* *More* > *Theme* offers the four themes of EH3D-STUDIO (Forge, Paper, Neon and Midnight); Forge stays the default.
* The settings page has the switch-off of the heaters of an idle 3D printer. Moving a CNC or laser machine by hand and the test fire follow the switch of the server: while it is off (the default of the server) the app only says so.
* The jobs scheduled for a time of day are listed, with why one was missed, and an operator can take one away (they are made in EH3D-STUDIO, and at its time the server only queues the job, held). The state of a Bambu Lab printer is read when asked, read only. Tested against simulated answers only. This part has not been compiled or run on an iPhone.

* **When something fails:** a held button (jog or test fire) lets go when the finger leaves, when the system takes the touch away and when the app leaves the screen; the stop of a laser uses the emergency stop of the server, with a job or without one; an answer that is not the server's counts as a failure, a stop too; a remembered session is kept while the server is out of reach at start; the camera is read through the same pinned connection as everything else. Written without a Mac: not compiled or tried on an iPhone.

The page of a machine also has the ring of LEDs of the head (off and three levels) and a Quality check card: it asks the server to look at the board with the camera of the drill head, judges the holes and the milled channels and shows the verdict as big as a sign (OK, NOT OK or cannot judge) with what was found, the profile (standard, fine pitch, prototype) and the calibration of the scale. The first screens (the splash with the mark, the wait while the session is restored and the sign-in with its icons, the eye for the password and the note on what is kept on the phone) follow the look of the other apps of the suite.

The page of a machine also shows the spindle of the machine (the original one or the one with a variable-frequency drive), with its limits and the top speed the node should be set to; an administrator chooses it and chooses what the server does with a job that asks for more (refuse it, or let it through cut down to the top of the spindle). A job lists the excesses it was let through with, the tools that were switched off for it and the holes or paths already done that it leaves out. The page of a free machine also has Prepare job: choose what is done (drilling, routing, both or a free G-code program) and the file from the phone; the server plans it, and the app lists the tools of the file with their count, lets you switch tools off or start at one (the ones before it in the order of the job are left out) and sends the job held: it is started in EH3D-STUDIO or on the panel of the machine, never from the phone. With both, two jobs are created and both stay held. A G-code program can be paused, cancelled and continued from the line where it stopped; the spindle and the coolant are started again only if you turn that option on (off by default).

When a G-code job goes on after a stop, the app says before the confirmation that the machine goes back on its own to where it stopped and starts the spindle if the program had it on; the switch of Prepare is for the coolant only. When the server does not go on with a stopped job by itself, the page of the job keeps its reason.

The card of the drill head also shows what its sensors say: how the last reading of the laser went (valid, weak signal, too much spread, out of range, sensor fault) with the distance, how long ago it was taken and the offset the laser was calibrated with; whether the pulses of the speed sensor are clean or noisy and how many were refused as noise; how many temperature sensors the node found on the wire (and a warning when it is only guessing which one to read); and the version of the node. A node that does not say shows nothing of this. The settings of the image of the camera, the calibration of the laser and the choice of the temperature sensor are made in the panel of the node: the server does not hand them on yet.

## 🧩 Role in EH3D

EH3D-IOS-CONTROL is the pocket screen of the EH3D workshop: it talks only to EH3D-SERVER, which runs the jobs on the machines (through EH3D-NODE-BUNGARD) and relays the camera of the drill head (EH3D-NODE-BUNGARD-AUX). Jobs are prepared in EH3D-STUDIO or BUNGARD-GUI, or in this app with Prepare job; this app follows them and stops them; it never starts, resumes or confirms them.

## 🏛️ Architecture

<p align="center">
  <img src="images/architecture.svg" alt="EH3D-IOS-CONTROL architecture: who uses it, what it holds and what it depends on" width="100%">
</p>

How the parts of this repository fit together: who uses it, what it holds and what it depends on. The picture is drawn from `docs/architecture.json` and checked against the code.

## 🖼️ Screenshots

<p align="center">
  <img src="images/screenshots/app-home.png" alt="app-home" width="30%">
</p>

<p align="center"><em>The machines of the workshop: free, working and waiting for the operator, with the stop of all of them.</em></p>

<p align="center">
  <img src="images/screenshots/app-machine.png" alt="app-machine" width="30%">
</p>

<p align="center"><em>One machine: the stop, the job in progress and the live 2D view with the place of the head.</em></p>

<p align="center">
  <img src="images/screenshots/app-viewer3d.png" alt="app-viewer3d" width="30%">
</p>

<p align="center"><em>The isometric view of the same job, turned with a finger, and its tools.</em></p>

<p align="center">
  <img src="images/screenshots/app-head.png" alt="app-head" width="30%">
</p>

<p align="center"><em>The drill head: the camera through the server, the turns, the temperature, the protect output and the measure of the table.</em></p>

<p align="center">
  <img src="images/screenshots/app-jobs.png" alt="app-jobs" width="30%">
</p>

<p align="center"><em>The jobs of the server with their states.</em></p>

<p align="center">
  <img src="images/screenshots/app-more.png" alt="app-more" width="30%">
</p>

<p align="center"><em>More: the session, the update from GitHub, the language and the help.</em></p>

<p align="center"><em>A drawing of the screens made with the same rules and a sample job, not a capture from a phone: the app has not been run on one.</em></p>

## 🚀 Quick start

You need a Mac with Xcode 15 or later, and an EH3D-SERVER on the network.

```bash
swift test                                   # the rules of the app (Eh3dCore)
brew install xcodegen && xcodegen generate   # then open EH3D-IOS-CONTROL.xcodeproj
python -I tools/ci_validate.py
```

Open the app, type the address of the server (and port 18200), press Connect and sign in. A server with no users asks for the set-up code it shows on its console and makes the first administrator.

## 🧪 Testing

`swift test` runs the tests of the Eh3dCore package: the readers of the server's JSON (fleet, jobs, head, measure), the position of the head and the geometry of the two views, the check of the address, the sealed keeping of the session, the comparison of versions, and the languages (the seven tables have the same phrases, and every phrase of the screens is in them). The screens are built with Xcode and are not covered by tests. They also read the examples of the answers that the tests of the server make, so an answer that changes without the app following fails here. The CI also builds the app target for the simulator with XcodeGen and checks that the built app shows the version and the build number of the project; that build can only be checked on GitHub. Both phone apps also walk the same files of cases (the summary, the link, the stop, the notices, the addresses and the fields they read), so one cannot differ from the other without a test failing. `python -I tools/check_app_parity.py` checks that the examples of the answers, the catalog of the refusals and the tables of the 8 languages are the same in both phone apps (only the phrases of what one system does and the other cannot may differ, each with its reason), and the CI prints how much of the code that holds rules these tests cover. A simulated server that goes away and comes back (the client talks to a stand-in that is unreachable, answers 503, answers as another service or refuses an old session, with a seeded run) checks that the app says connected, stale, no connection or wrong server at the right moment, waits longer between retries, and is connected again with the first good answer. It has not run against a real server on a phone. `python -I tools/sync_settings_contract.py --check` checks that the copy of the settings contract of the server (and the table of the sentences of its page) is valid and, with EH3D-SERVER next to this repository, the same file as the server's; `check_app_parity.py` also checks that both apps carry the same copy and the same table. The same check writes the SHA-256 of the copy into `ContractHash.swift` and verifies it, and the app compares it with the `contract_hash` that the server gives, so it can say when the settings list of the server is not its copy. Simulated and hostile answers of the list of 3D printers (`printer_cases.json`, shared by both apps) check that what is unknown stays unknown, that a switched off list shows nothing and that the app has no request that could send anything to a printer. It also tests that an order that moves a machine is sent once, that nothing starts from old data, that an order with no answer says it may have arrived and that a plan that comes back late is thrown away. The CI runs it with `--against-server`, which fails when the server has a setting, a warning or a refusal code that the app has not copied. Switching the backups of the server on asks again for the password and, with two-step sign-in, a code.

## 🏗️ Build & Release

The version lives in `eh3d.project.json` and in `project.yml`, and each version has its entry in [CHANGELOG.md](CHANGELOG.md). The app is built and signed with Xcode on a Mac with the maintainer's own Apple account; a release on GitHub carries the source and, when one has been built, the archive of the app.

## 📂 Repository Structure

<p align="center">
  <img src="images/repository-structure.svg" alt="Repository structure of EH3D-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Text version of the tree</summary>

```text
EH3D-IOS-CONTROL/
├── Sources/Eh3dCore/
│   ├── Models.swift Prepare.swift Geometry.swift     what the server says; the drawing rules
│   ├── Eh3dApi.swift Connection.swift                the API client and the connection
│   ├── ServerEndpoint.swift SessionVault.swift       the address checks and the sealed session
│   ├── Tr.swift ServerErrors.swift Resources/        the 8 languages, the refusal texts
│   ├── SettingsContract.swift                        the server settings from its contract
│   └── MjpegParser.swift Trust.swift Support.swift   the camera stream, the pins, the small pieces
├── App/
│   ├── Eh3dApp.swift AppModel.swift                  the app and its state
│   ├── RootView.swift HomeView.swift                 sign-in, machines, machine, jobs
│   ├── Viewers.swift MoreView.swift Theme.swift      the 2D and 3D views, more, the Forge theme
│   ├── SettingsView.swift                            the page of the settings of the server
│   ├── PrepareView.swift                             the page that prepares a job
│   ├── QualityView.swift SpindleView.swift           the ring of LEDs, the quality check and the spindle
│   └── Platform/                                     the Keychain and the certificate pins
├── Tests/                                            the tests of the package
├── Package.swift                                     the Swift package
├── project.yml                                       the Xcode project
├── docs/                                             the sources of the pictures
├── tools/                                            the checks of CI
├── images/                                           banner and the pictures of the README
├── .github/                                          CI workflow
├── eh3d.project.json                                 manifest: version, role, maturity
├── CHANGELOG.md                                      what changed in each version
├── SECURITY.md SUPPORT.md                            report a vulnerability, ask
├── CONTRIBUTING.md                                   how to contribute
├── CODE_OF_CONDUCT.md                                the code of conduct
└── LICENSE                                           the licence
```

</details>

## 🗺️ Roadmap & Known limits

**Known limits today**

* The app has not been run on a iPhone, against a real server or with a machine.
* The position of the head is an estimate from the steps done; the server does not report the real position of the machine.
* The emergency stop goes through the server and the network: it is not a physical stop.
* The camera has never shown a real image and the measure of the table has never been taken with a real laser.

**Next**

* Sign in to the EH3D-SERVER of the workshop and follow a real job.
* Show the true position of the head when the server reports it.
* Notices work only while the app is in sight: iOS does not let an app ask the server in the background at a useful rhythm, so a machine that waits for the operator is told only when the app is opened. The code for notices with the app closed (through the push service of the server and Firebase) is written and off: it needs the owner's Firebase project and the push key of his Apple developer account, and it has not been tried.
* Choose the file from the files kept on the server instead of the phone (the server has no list of files yet).

## 🌍 Languages

The README exists in English, Spanish, French, Italian, German, Chinese, Japanese and European Portuguese. The app itself speaks the same eight languages (the ones of the EH3D programs on the computer); a phrase that a language does not have is shown in English.

| Code | Language | Code | Language | Code | Language | Code | Language |
|---|---|---|---|---|---|---|---|
| `en` | English | `es` | Español | `it` | Italiano | `de` | Deutsch |
| `fr` | Français | `pt` | Português | `zh` | 中文 | `ja` | 日本語 |

## 🔗 Related Projects

* [EH3D-SERVER](https://github.com/JuanenRac/EH3D-SERVER): the center of the EH3D family: it runs the jobs on the machines and gives this app everything it shows
* [EH3D-STUDIO](https://github.com/JuanenRac/EH3D-STUDIO): the pages where the machines are added and the jobs are prepared
* [EH3D-BUNGARD-GUI](https://github.com/JuanenRac/EH3D-BUNGARD-GUI): the program on the computer that prepares drilling and routing jobs and runs them
* [EH3D-NODE-BUNGARD-AUX](https://github.com/JuanenRac/EH3D-NODE-BUNGARD-AUX): the node of the drill head: the camera, the laser and the sensors this app shows
* [EH3D-ANDROID-CONTROL](https://github.com/JuanenRac/EH3D-ANDROID-CONTROL): the Android and the iPhone apps are twins: the same rules and the same screens

## 📚 Documentation

* [The API of the server](https://github.com/JuanenRac/EH3D-SERVER/blob/main/docs/API.md): what this app reads and asks.
* [Differences between the Android and the iPhone apps](docs/PLATFORM_DIFFERENCES.md): what the system forces to be different.
* [Changelog](CHANGELOG.md)

## 🤝 Contributing & Community

* Before a pull request run `swift test` and `python -I tools/ci_validate.py`: both must pass. See [CONTRIBUTING.md](CONTRIBUTING.md) and the [code of conduct](CODE_OF_CONDUCT.md).
* Every text the app shows is in the tables of `Sources/Eh3dCore/Resources/i18n` in all 8 languages; a test keeps them complete.
* Report a vulnerability privately: [SECURITY.md](SECURITY.md). Questions, ideas and reports: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTHOR

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENSE

Software: GPL-3.0-or-later. See [LICENSE](LICENSE). Hardware designs of the suite use CERN OHL-S.
