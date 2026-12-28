#!/usr/bin/env python3
# =============================================================================
# EH3D phone apps - tools/sync_settings_contract.py
# Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
# GPL-3.0-or-later - see LICENSE
# =============================================================================
"""Keeps the copy of the settings contract of the server that the app draws its page of settings from, the table of texts of that page and the copy of the catalog of warnings (`warning-codes.json`, the sentence of every warning of a job in eight languages).

    python tools/sync_settings_contract.py --check     # exit 1 when the copy is not the file of the server (next to this repository), is not a valid contract or its hash file is stale
    python tools/sync_settings_contract.py --check --against-server    # also exit 1 when a copy (contract, warnings, error codes) is behind EH3D-SERVER: the sibling or, without one, its main on GitHub
    python tools/sync_settings_contract.py --write     # copies docs/settings-contract.json, warning-codes.json and error-codes.json of the sibling EH3D-SERVER and writes the hash of the copy

The server writes `docs/settings-contract.json` (document `eh3d.settings.contract/1`) from its own code. The app keeps a copy (Android: `app/src/main/assets/settings-contract.json`; iPhone:
`Sources/Eh3dCore/Resources/settings-contract.json`), used when the live contract (`GET /api/v1/settings/contract`) cannot be read. With the sibling next to this repository the check compares
the two files; without it (a checkout of this repository alone, the CI) it validates the copy against the schema the app understands: the eight languages, the types, the ranges, the groups and
the keys, which are unique. The table `settings-texts.json` next to it (the sentences of the page itself, in the same eight languages) is checked too: the same keys in every language, no blank
text and the same `{holes}` in every language. No network is used, except by `--against-server` when the server is not next to this repository; that is what the CI runs, so a server that
moves on turns the next run of this repository red.

The server also gives the SHA-256 of that file (with LF line ends) as `contract_hash` in the full contract and in the light view of the values (`GET /api/v1/settings/values`). The app keeps the
hash of its copy in a source file (Android: `model/ContractHash.kt`; iPhone: `Sources/Eh3dCore/ContractHash.swift`), written by --write and checked against the copy by --check even without the
server, and compares the two, so it can say when the server has another list of settings than the copy the app carries.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FOLDERS = (ROOT / "app" / "src" / "main" / "assets", ROOT / "Sources" / "Eh3dCore" / "Resources")
FOLDER = next((f for f in FOLDERS if f.is_dir()), FOLDERS[0])
COPY = FOLDER / "settings-contract.json"
TEXTS = FOLDER / "settings-texts.json"
ANDROID_HASH = ROOT / "app" / "src" / "main" / "java" / "es" / "electrohobby3d" / "eh3d" / "model" / "ContractHash.kt"
IOS_HASH = ROOT / "Sources" / "Eh3dCore" / "ContractHash.swift"
HASH_FILE = ANDROID_HASH if FOLDER == FOLDERS[0] else IOS_HASH
SIBLING = ROOT.parent / "EH3D-SERVER" / "docs" / "settings-contract.json"
WARNINGS_COPY = FOLDER / "warning-codes.json"
WARNINGS_SIBLING = ROOT.parent / "EH3D-SERVER" / "docs" / "warning-codes.json"
WARNING_LANGUAGES = ["en", "es", "de", "fr", "it", "ja", "zh", "pt-PT"]
# the catalog of the refusal codes, kept with the tests of the app
CATALOGS = (ROOT / "app" / "src" / "test" / "resources", ROOT / "Tests" / "Eh3dCoreTests" / "Catalog")
ERRORS_COPY = (CATALOGS[0] if FOLDER == FOLDERS[0] else CATALOGS[1]) / "error-codes.json"
ERRORS_SIBLING = ROOT.parent / "EH3D-SERVER" / "docs" / "error-codes.json"
SERVER_MAIN = "https://raw.githubusercontent.com/JuanenRac/EH3D-SERVER/main/docs/"

SCHEMA = "eh3d.settings.contract/1"
LANGUAGES = ["en", "es", "de", "fr", "it", "ja", "zh", "pt"]
TYPES = {"boolean", "integer", "string", "enum", "list"}
APPLY = {"now", "restart"}
VIA = {"policy", "api", "file"}
RISKS = {"none", "security", "exposure", "capacity", "machine", "data"}
HOLE = re.compile(r"\{[a-z_]+\}")


def read_json(path: Path) -> object:
    """The JSON document of a file; a file that is not valid JSON is a problem for the caller to report."""
    return json.loads(path.read_text(encoding="utf-8"))


def normalised(path: Path) -> str:
    """The text of a file with line ends as LF, so a checkout with CRLF compares equal to the one with LF."""
    return path.read_bytes().decode("utf-8").replace("\r\n", "\n")


def contract_hash(path: Path) -> str:
    """The SHA-256 (lower-case hexadecimal) of a file with its line ends as LF: the `contract_hash` the server gives for the same document."""
    return hashlib.sha256(normalised(path).encode("utf-8")).hexdigest()


def hash_file_text(digest: str, swift: bool | None = None) -> str:
    """The text of the source file that holds the hash of the copy, for a digest (Swift for the iPhone app, Kotlin for the Android one)."""
    if swift is None:
        swift = HASH_FILE == IOS_HASH
    head = (
        "// The SHA-256 of the copy of the settings contract kept in the app (settings-contract.json, line ends as LF): the `contract_hash` that the server gives when its contract is this\n"
        "// document. Written by tools/sync_settings_contract.py --write and checked by --check and by the tests; do not edit by hand. GPL-3.0-or-later.\n"
    )
    if swift:
        return head + "\npublic let contractCopyHash = \"" + digest + "\"\n"
    return head + "package es.electrohobby3d.eh3d.model\n\nconst val CONTRACT_COPY_HASH = \"" + digest + "\"\n"


def hash_problem() -> str | None:
    """What is wrong with the file that holds the hash of the copy, or None when it is the hash of the copy."""
    wanted = hash_file_text(contract_hash(COPY))
    if not HASH_FILE.is_file() or HASH_FILE.read_bytes().decode("utf-8").replace("\r\n", "\n") != wanted:
        return f"{HASH_FILE.relative_to(ROOT).as_posix()} is not the hash of the copy (python tools/sync_settings_contract.py --write)"
    return None


def _texts(entry: dict, field: str, where: str) -> list[str]:
    value = entry.get(field)
    if not isinstance(value, dict):
        return [f"{where}: '{field}' is not a table of texts"]
    return [f"{where}: '{field}' has no text in {lang}" for lang in LANGUAGES if not str(value.get(lang, "")).strip()]


def schema_problems(doc: object) -> list[str]:
    """What is wrong with a contract document, judged by what the app needs to draw a page from it (no hardware, no server)."""
    if not isinstance(doc, dict):
        return ["the contract is not a JSON object"]
    if doc.get("schema") != SCHEMA:
        return [f"schema is {doc.get('schema')!r}, the app understands {SCHEMA!r}"]
    problems: list[str] = []
    if doc.get("languages") != LANGUAGES:
        problems.append(f"languages are {doc.get('languages')!r}, expected {LANGUAGES!r}")
    groups = doc.get("groups")
    group_ids: list[str] = []
    if not isinstance(groups, list) or not groups:
        problems.append("groups is empty")
    else:
        for g in groups:
            if not isinstance(g, dict) or not isinstance(g.get("id"), str):
                problems.append(f"a group has no id: {g!r}")
                continue
            group_ids.append(g["id"])
            problems += _texts(g, "label", f"group {g['id']}")
        if len(set(group_ids)) != len(group_ids):
            problems.append("a group id is repeated")
    settings = doc.get("settings")
    if not isinstance(settings, list) or not settings:
        return problems + ["settings is empty"]
    seen: set[str] = set()
    for s in settings:
        if not isinstance(s, dict) or not isinstance(s.get("key"), str):
            problems.append(f"a setting has no key: {s!r}")
            continue
        key = s["key"]
        if key in seen:
            problems.append(f"{key}: the key is repeated")
        seen.add(key)
        if s.get("group") not in group_ids:
            problems.append(f"{key}: group {s.get('group')!r} is not one of the groups")
        if s.get("type") not in TYPES:
            problems.append(f"{key}: type {s.get('type')!r} is not one of {sorted(TYPES)}")
        if s.get("apply") not in APPLY:
            problems.append(f"{key}: apply {s.get('apply')!r} is not now or restart")
        if s.get("risk") not in RISKS:
            problems.append(f"{key}: risk {s.get('risk')!r} is not one of {sorted(RISKS)}")
        if not isinstance(s.get("secret"), bool):
            problems.append(f"{key}: secret is not true or false")
        if "default" not in s:
            problems.append(f"{key}: no default")
        write = s.get("write")
        if not isinstance(write, dict) or write.get("via") not in VIA:
            problems.append(f"{key}: write.via is not policy, api or file")
        elif write["via"] in ("policy", "api") and not (write.get("method") and str(write.get("path", "")).startswith("/api/v1/")):
            problems.append(f"{key}: a key written by the policy has no method and path")
        if s.get("type") == "integer":
            low, high = s.get("min"), s.get("max")
            if not (isinstance(low, int) and isinstance(high, int)) or isinstance(low, bool) or isinstance(high, bool):
                problems.append(f"{key}: an integer without min and max")
            elif low > high:
                problems.append(f"{key}: min {low} is over max {high}")
        if s.get("type") == "enum" and not (isinstance(s.get("values"), list) and s["values"]):
            problems.append(f"{key}: an enum without values")
        for field in ("label", "help", "warning"):
            problems += _texts(s, field, key)
    return problems


def texts_problems(doc: object) -> list[str]:
    """What is wrong with the table of the sentences of the page: `{key: {language: text}}` with the eight languages in each key, no blank text and the same holes in each language."""
    if not isinstance(doc, dict) or not doc:
        return ["settings-texts.json is not a table of texts"]
    problems: list[str] = []
    for key, row in sorted(doc.items()):
        if not isinstance(row, dict):
            problems.append(f"{key}: is not a table of languages")
            continue
        if sorted(row) != sorted(LANGUAGES):
            problems.append(f"{key}: has the languages {sorted(row)}, expected {sorted(LANGUAGES)}")
            continue
        blank = [lang for lang in LANGUAGES if not isinstance(row[lang], str) or not row[lang].strip()]
        if blank:
            problems.append(f"{key}: blank text in {', '.join(blank)}")
            continue
        holes = sorted(HOLE.findall(row["en"]))
        problems += [f"{key}: the holes of {lang} are {sorted(HOLE.findall(row[lang]))}, the English ones are {holes}" for lang in LANGUAGES if sorted(HOLE.findall(row[lang])) != holes]
    return problems


def warnings_problems(doc: object) -> list[str]:
    """What is wrong with the catalog of warnings: a list of codes, each with its sentence in the eight languages of the server (`pt-PT` for European Portuguese)."""
    if not isinstance(doc, list) or not doc:
        return ["warning-codes.json is not a list of warnings"]
    problems: list[str] = []
    seen: set[str] = set()
    for entry in doc:
        code = entry.get("code") if isinstance(entry, dict) else None
        if not isinstance(code, str) or not code:
            problems.append(f"a warning has no code: {entry!r}")
            continue
        if code in seen:
            problems.append(f"{code}: the code is repeated")
        seen.add(code)
        message = entry.get("message")
        problems += [f"{code}: no sentence in {lang}" for lang in WARNING_LANGUAGES if not isinstance(message, dict) or not str(message.get(lang, "")).strip()]
    return problems


def server_text(name: str) -> str:
    """docs/<name> of EH3D-SERVER with LF line ends: from the folder next to this repository when there is one, else from the main branch of the public repository."""
    sibling = SIBLING.parent / name
    if sibling.is_file():
        return normalised(sibling)
    request = urllib.request.Request(SERVER_MAIN + name, headers={"User-Agent": "eh3d-sync-settings-contract"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return response.read().decode("utf-8").replace("\r\n", "\n")


def behind_problems(read=server_text) -> list[str]:
    """Which copies are not what the server says now; a server that cannot be read is a problem too (a check that cannot run is a failure)."""
    problems: list[str] = []
    for copy in (COPY, WARNINGS_COPY, ERRORS_COPY):
        try:
            mine, theirs = normalised(copy), read(copy.name)
            # the contract is compared byte for byte (its hash is compared with the one of the server), the catalogs as data
            same = mine == theirs if copy == COPY else json.loads(mine) == json.loads(theirs)
        except (OSError, ValueError) as e:
            problems.append(f"{copy.name} could not be compared with the server: {e}")
            continue
        if not same:
            problems.append(f"{copy.name} is behind docs/{copy.name} of EH3D-SERVER (python tools/sync_settings_contract.py --write)")
    return problems


def check(against_server: bool = False) -> int:
    """0 when the copy is a valid contract, the table of texts is valid and, with the sibling next to this repository, the copy is the same file as the server's.
    With [against_server] the three copies must also be the ones the server says now."""
    problems: list[str] = []
    mode = "schema only"
    doc: object = None
    if not COPY.is_file():
        print(f"SETTINGS_CONTRACT=FAIL: {COPY.relative_to(ROOT).as_posix()} is missing (python tools/sync_settings_contract.py --write)")
        return 1
    try:
        doc = read_json(COPY)
    except (OSError, ValueError) as e:
        print(f"SETTINGS_CONTRACT=FAIL: the copy is not valid JSON: {e}")
        return 1
    problems += schema_problems(doc)
    if not problems and SIBLING.is_file():
        mode = "against the server"
        if normalised(COPY) != normalised(SIBLING):
            problems.append("the copy differs from docs/settings-contract.json of EH3D-SERVER (python tools/sync_settings_contract.py --write)")
    if not problems:
        stale = hash_problem()
        if stale:
            problems.append(stale)
    if not TEXTS.is_file():
        problems.append(f"{TEXTS.relative_to(ROOT).as_posix()} is missing")
    else:
        try:
            problems += texts_problems(read_json(TEXTS))
        except (OSError, ValueError) as e:
            problems.append(f"settings-texts.json is not valid JSON: {e}")
    if not WARNINGS_COPY.is_file():
        problems.append(f"{WARNINGS_COPY.relative_to(ROOT).as_posix()} is missing (python tools/sync_settings_contract.py --write)")
    else:
        try:
            problems += warnings_problems(read_json(WARNINGS_COPY))
            if not problems and WARNINGS_SIBLING.is_file() and normalised(WARNINGS_COPY) != normalised(WARNINGS_SIBLING):
                problems.append("warning-codes.json differs from docs/warning-codes.json of EH3D-SERVER (python tools/sync_settings_contract.py --write)")
        except (OSError, ValueError) as e:
            problems.append(f"warning-codes.json is not valid JSON: {e}")
    if against_server:
        behind = behind_problems()
        problems += behind
        if not behind:
            mode = "up to date with the server"
    for p in problems:
        print(f"  {p}")
    if problems:
        print(f"SETTINGS_CONTRACT=FAIL ({len(problems)} problem(s))")
        return 1
    count = len(doc["settings"]) if isinstance(doc, dict) else 0
    print(f"SETTINGS_CONTRACT=PASS ({count} settings, {mode}, hash {contract_hash(COPY)[:12]})")
    return 0


def write() -> int:
    """Copies the contract of the sibling server into the app, after checking it is a contract the app understands."""
    if not SIBLING.is_file():
        print("SETTINGS_CONTRACT=FAIL: EH3D-SERVER is not next to this repository, there is nothing to copy")
        return 1
    problems = schema_problems(read_json(SIBLING))
    if problems:
        for p in problems:
            print(f"  {p}")
        print("SETTINGS_CONTRACT=FAIL: the file of the server is not a contract the app understands")
        return 1
    COPY.parent.mkdir(parents=True, exist_ok=True)
    COPY.write_bytes(normalised(SIBLING).encode("utf-8"))
    HASH_FILE.parent.mkdir(parents=True, exist_ok=True)
    HASH_FILE.write_bytes(hash_file_text(contract_hash(COPY)).encode("utf-8"))
    if WARNINGS_SIBLING.is_file():
        warning_problems = warnings_problems(read_json(WARNINGS_SIBLING))
        if warning_problems:
            for p in warning_problems:
                print(f"  {p}")
            print("SETTINGS_CONTRACT=FAIL: the catalog of warnings of the server is not one the app understands")
            return 1
        WARNINGS_COPY.write_bytes(normalised(WARNINGS_SIBLING).encode("utf-8"))
        print(f"copied {WARNINGS_SIBLING.name} to {WARNINGS_COPY.relative_to(ROOT).as_posix()}")
    if ERRORS_SIBLING.is_file():
        ERRORS_COPY.write_bytes(normalised(ERRORS_SIBLING).encode("utf-8"))
        print(f"copied {ERRORS_SIBLING.name} to {ERRORS_COPY.relative_to(ROOT).as_posix()}")
    print(f"copied {SIBLING.name} to {COPY.relative_to(ROOT).as_posix()} and wrote {HASH_FILE.relative_to(ROOT).as_posix()}")
    return check()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Check or refresh the copy of the settings contract of the server.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="verify the copy (the default)")
    mode.add_argument("--write", action="store_true", help="copy the contract of the sibling EH3D-SERVER")
    parser.add_argument("--against-server", action="store_true", help="with --check: fail when a copy is behind EH3D-SERVER (sibling folder, else its main on GitHub)")
    args = parser.parse_args(argv)
    return write() if args.write else check(args.against_server)


if __name__ == "__main__":
    sys.exit(main())
