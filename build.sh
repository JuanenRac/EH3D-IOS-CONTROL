#!/usr/bin/env bash
# =============================================================================
# EH3D-IOS-CONTROL - build.sh
# Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
# GPL-3.0-or-later - see LICENSE
# =============================================================================
# EH3D-IOS-CONTROL build launcher: the tests of the package (the screens are built with Xcode). GPL-3.0-or-later.
# Without the pretty runner (no python3) the window still waits before it closes; NOPAUSE=1 skips the wait.
if [ -z "${NOPAUSE:-}" ] && [ -t 0 ]; then trap 'printf "\nPress Enter to close..."; read -r _' EXIT; fi
cd "$(dirname "$0")" && swift test
