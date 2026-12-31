# =============================================================================
# EH3D-IOS-CONTROL - tools/check_app_parity.py
# Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
# GPL-3.0-or-later - see LICENSE
# =============================================================================
# EH3D phone apps - tools/check_app_parity.py: what the Android app and the iPhone app must hold the same, besides the case files (tools/check_shared_cases.py):
# the examples of the answers of the server, the catalog of the refusal codes, the tables of the 8 languages and the files of the settings page (the copy of the settings contract of the server and the
# table of its sentences in eight languages). The only phrase that may be in the iPhone tables and not in the Android ones is the
# phrases of IOS_ONLY, none today (docs/PLATFORM_DIFFERENCES.md says why a phrase may be on one side only).
#   python -I tools/check_app_parity.py [--other FOLDER_OF_THE_OTHER_REPOSITORY]
# Without --other it looks for the sibling folder of the other app and, when there is none, asks GitHub (the public repository, main branch; or the branch named by EH3D_PARITY_REF when the other app has it,
# so that the two pull requests of a change that touches both apps are compared with each other).
# Exit code: 0 they agree, 1 they differ or a folder is missing, 2 the other side could not be read (a check that cannot run is a failure).
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

OWNER = "JuanenRac"
APPS = {
    "android": {"repo": "EH3D-ANDROID-CONTROL", "examples": "app/src/test/resources/api-examples", "catalog": "app/src/test/resources", "i18n": "app/src/main/assets/i18n", "assets": "app/src/main/assets"},
    "ios": {"repo": "EH3D-IOS-CONTROL", "examples": "Tests/Eh3dCoreTests/Examples", "catalog": "Tests/Eh3dCoreTests/Catalog", "i18n": "Sources/Eh3dCore/Resources/i18n", "assets": "Sources/Eh3dCore/Resources"},
}
CATALOG_FILE = "error-codes.json"
# the files that both apps carry byte for byte as data: the copy of the contract of the server, the sentences of the settings page in eight languages, the catalog of warnings of the server and the texts of the page of the objects of a laser job
ASSET_FILES = ("settings-contract.json", "settings-texts.json", "warning-codes.json", "laser-objects-texts.json")
# the phrases that only the iPhone app has, with the reason (the system makes the difference)
IOS_ONLY: dict = {}
IOS_ONLY["No se ha podido comprobar si hay una versión nueva."] = "the Android updater already tells a failed look with the error of the download; the iPhone only looks at the version"

# the phrases that only the Android app has, with the reason (the system makes the difference)
ANDROID_ONLY: dict = {}

_LISTEN = "the listening while a job runs is a foreground service of Android; the iPhone does not let an app go on asking in the background"
ANDROID_ONLY.update({phrase: _LISTEN for phrase in (
    "Escucha del trabajo", "Escuchando mientras hay un trabajo en marcha.", "Avisar al instante mientras hay un trabajo (sin Google)",
    "Apagado por defecto. Mientras haya un trabajo, la app pregunta a su servidor cada pocos segundos aunque no esté a la vista; se apaga sola al terminar.",
)})

_UPDATE = "the iPhone app does not download its own updates (it only links to the release): the checks of the downloaded APK are Android's"
ANDROID_ONLY.update({phrase: _UPDATE for phrase in (
    "Los datos del lanzamiento son demasiado grandes.", "La descarga del APK supera el tamaño máximo permitido.",
    "El lanzamiento no publica la huella SHA-256 del APK: no se puede comprobar y no se instala.", "No se pudo leer quién firmó el APK descargado: no se instala.",
)})

_RECORD = "the iPhone app does not download its own updates, so the checks of the signed record of a release are Android's"
ANDROID_ONLY.update({phrase: _RECORD for phrase in (
    "El lanzamiento no publica su registro firmado (eh3d-release.json y eh3d-release.json.sig): no se instala.",
    "La firma del registro del lanzamiento no es válida: no se instala.",
    "El registro firmado no es de esta aplicación o de esta versión: no se instala.",
    "El APK descargado no coincide con el registro firmado: no se instala.",
)})

_SERVER_APP = "an iPhone cannot install an app by itself, so only the Android app takes its new version from the server"
ANDROID_ONLY.update({phrase: _SERVER_APP for phrase in (
    "El APK descargado no es la versión que anunció el servidor.", "El archivo descargado no coincide con la huella SHA-256 que dio el servidor: no se instala.",
    "No se pudo preguntar a su servidor por la app: %s", "Actualización desde su servidor", "Preguntar al abrir si su servidor tiene una versión nueva",
    "Activado por defecto. Solo avisa: no se descarga ni se instala nada si usted no lo acepta. El servidor tiene que ofrecerla (interruptor app_update_offer).",
    "Su servidor tiene una versión nueva de la app: %s", "Ahora no", "Buscar en el servidor", "Su servidor no tiene una versión más nueva.",
)})

_OVERLAY = "only Android lets another app draw over this one; the iPhone has no overlays to guard against"
ANDROID_ONLY.update({phrase: _OVERLAY for phrase in (
    "Ignorar los toques cuando otra app se dibuja encima",
    "Activado por defecto. Otra app no puede pulsar por usted Reanudar, Confirmar ni las órdenes Bambu tapando la pantalla; los botones de parada funcionan siempre.", "Activado por defecto. Otra app no puede pulsar por usted las órdenes Bambu tapando la pantalla; los botones de parada funcionan siempre.",
)})

_LOCK = "the title of the question of the unlock: the iPhone asks with the reason alone"
ANDROID_ONLY.update({phrase: _LOCK for phrase in ("Confirmar la orden",)})

_LOCKED_SCREEN = "on the iPhone what a notice shows on the locked screen is chosen in the settings of the system, not by the app"
ANDROID_ONLY.update({phrase: _LOCKED_SCREEN for phrase in (
    "Mostrar los avisos en la pantalla bloqueada",
    "Apagado por defecto: la pantalla bloqueada solo dice que una máquina necesita atención; los detalles se ven al desbloquear el móvil.",
)})
IOS_ONLY.update({phrase: _LOCKED_SCREEN for phrase in (
    "Mostrar los detalles en los avisos",
    "Apagado por defecto: los avisos solo dicen que una máquina necesita atención, también con el móvil desbloqueado; los detalles se ven en la app.",
)})


_LOCAL_NETWORK = "only Android has the app ask for the local network and say when it is missing; the iPhone asks by itself with the sentence of NSLocalNetworkUsageDescription"
ANDROID_ONLY.update({phrase: _LOCAL_NETWORK for phrase in (
    "Permiso de red local", "Permitir", "Abrir los ajustes",
    "Tu servidor EH3D suele estar en la misma red que este teléfono (Wi-Fi). Desde Android 17 la app necesita tu permiso para conectar con él. Sin el permiso no hay conexión, ni estado de las máquinas, ni botón de parada que llegue.",
    "En los ajustes del teléfono figura como «Dispositivos cercanos». Con una VPN o con un servidor en Internet puede no hacer falta.",
    "Falta el permiso de red local («Dispositivos cercanos»): Android no deja a la app llegar a tu servidor. Concédalo y vuelva a conectar.",
)})


_WATCH = "the watch of the machines with the app closed is a periodic job and a service of Android; the iPhone does not let an app go on asking in the background"
ANDROID_ONLY.update({phrase: _WATCH for phrase in (
    "EH3D no puede vigilar las máquinas con la app cerrada: abra la app y compruebe la sesión y la conexión.",
    "Necesita la sesión guardada: entre marcando «Recordarme».",
)})


# fixes that the iPhone app has first: not a difference of the system. The Android app is to get them; then these lines are removed
_TO_PORT = "a fix of the iPhone app that the Android app does not have yet: to be ported (docs/PLATFORM_DIFFERENCES.md)"
IOS_ONLY.update({phrase: _TO_PORT for phrase in (
    "Datos del cabezal de hace %d s: no son actuales.",
    "Sin vídeo desde hace %d s",
    "El servidor no ha dado la lista de estas máquinas: se muestra la anterior.",
    "El trabajo ha fallado.",
    "La máquina está en alarma o en error: mírela.",
    "PARADA AÚN SIN RESPUESTA: %s no ha contestado. No espere: use ya la parada física de la máquina.",
    "La parada de todas NO ha dado resultado y la app no conocía ninguna máquina: no se ha podido pedir ninguna parada. Use la parada física de cada máquina.",
    "La orden de detener la impresión puede no haber llegado a la impresora. Mírela y deténgala en su pantalla si sigue imprimiendo.",
    "El enclavamiento se ha soltado, pero la impresora NO se ha reiniciado: %s",
    "El servidor no respondió: el trabajo puede haberse creado. Mire la lista de trabajos antes de repetirlo.",
    "El servidor no respondió: el cambio puede haber llegado. Los ajustes se vuelven a leer.",
    "Empareje este servidor con el código QR de Studio: su certificado es de una autoridad propia y este teléfono aún no lo conoce.",
)})


def load_folder(folder: Path) -> dict:
    """File name -> the JSON it holds, for the .json files of a folder."""
    return {p.name: json.loads(p.read_bytes().decode("utf-8")) for p in sorted(folder.glob("*.json"))}


def compare_documents(label: str, android: dict, ios: dict) -> list:
    """The problems between two sets of JSON documents that must be equal as data (the layout of the text does not matter)."""
    problems = [f"{label}: {n} is only in the Android app" for n in sorted(set(android) - set(ios))]
    problems += [f"{label}: {n} is only in the iPhone app" for n in sorted(set(ios) - set(android))]
    problems += [f"{label}: {n} differs" for n in sorted(set(android) & set(ios)) if android[n] != ios[n]]
    return problems


def compare_tables(android: dict, ios: dict, ios_only: dict = IOS_ONLY) -> list:
    """The problems between the tables of languages: the same files, every phrase of Android in iOS with the same translation, and in iOS only the phrases that are allowed."""
    problems = [f"i18n: {n} is only in the Android app" for n in sorted(set(android) - set(ios))]
    problems += [f"i18n: {n} is only in the iPhone app" for n in sorted(set(ios) - set(android))]
    for name in sorted(set(android) & set(ios)):
        mine, other = android[name], ios[name]
        if not isinstance(mine, dict) or not isinstance(other, dict):
            problems.append(f"i18n: {name} is not a table of phrases")
            continue
        problems += [f"i18n: {name}: a phrase of the Android app is not in the iPhone app: {k}" for k in sorted(set(mine) - set(other) - set(ANDROID_ONLY))]
        problems += [f"i18n: {name}: a phrase only the iPhone app has and is not allowed: {k}" for k in sorted(set(other) - set(mine) - set(ios_only))]
        problems += [f"i18n: {name}: the translation of a phrase differs: {k}" for k in sorted(set(mine) & set(other)) if mine[k] != other[k]]
    return problems


def compare_all(android: dict, ios: dict) -> list:
    """Every comparison; each side is {"examples": {...}, "catalog": {...}, "i18n": {...}, "assets": {...}}."""
    problems = compare_documents("examples", android["examples"], ios["examples"])
    problems += compare_documents("catalog", android["catalog"], ios["catalog"])
    problems += compare_tables(android["i18n"], ios["i18n"])
    problems += compare_documents("assets", android.get("assets", {}), ios.get("assets", {}))
    return problems


def read_side(root: Path, app: str) -> dict:
    where = APPS[app]
    catalog = load_folder(root / where["catalog"])
    assets = load_folder(root / where["assets"]) if (root / where["assets"]).is_dir() else {}
    return {"examples": load_folder(root / where["examples"]), "catalog": {CATALOG_FILE: catalog[CATALOG_FILE]} if CATALOG_FILE in catalog else {}, "i18n": load_folder(root / where["i18n"]),
            "assets": {name: assets[name] for name in ASSET_FILES if name in assets}}


def _get(url: str) -> bytes:
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "eh3d-check-app-parity"}
    if os.environ.get("GITHUB_TOKEN"):
        headers["Authorization"] = "Bearer " + os.environ["GITHUB_TOKEN"]  # the token of the run lifts the limit of anonymous requests
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=30) as response:
        return response.read()


def parity_ref() -> str:
    """The branch of the other app to compare with: the one named by EH3D_PARITY_REF (the branch of a pull request), else main."""
    ref = os.environ.get("EH3D_PARITY_REF", "").strip()
    return ref if ref else "main"


def github_folder(repo: str, rel: str, only=(), ref: str = "") -> dict:
    """The JSON files of a folder of the public repository (the branch `ref`, main by default, and main again when the other app has no such branch); with `only` (a name or a list of names), just those files."""
    wanted = {only} if isinstance(only, str) else set(only)
    ref = ref or parity_ref()
    try:
        listing = json.loads(_get(f"https://api.github.com/repos/{OWNER}/{repo}/contents/{rel}?ref={urllib.parse.quote(ref, safe='')}"))
    except urllib.error.HTTPError as why:
        if why.code != 404 or ref == "main":
            raise
        listing = json.loads(_get(f"https://api.github.com/repos/{OWNER}/{repo}/contents/{rel}?ref=main"))
    out = {}
    for item in listing:
        if item.get("type") == "file" and item["name"].endswith(".json") and (not wanted or item["name"] in wanted):
            out[item["name"]] = json.loads(_get(item["download_url"]).decode("utf-8"))
    return out


def read_github(app: str) -> dict:
    where = APPS[app]
    ref = parity_ref()
    if ref != "main":
        try:
            _get(f"https://api.github.com/repos/{OWNER}/{where['repo']}/branches/{urllib.parse.quote(ref, safe='')}")
        except urllib.error.HTTPError as why:
            if why.code != 404:
                raise
            ref = "main"  # the other app has no branch of that name: its main is what this change must agree with
    return {"examples": github_folder(where["repo"], where["examples"], ref=ref), "catalog": github_folder(where["repo"], where["catalog"], CATALOG_FILE, ref=ref), "i18n": github_folder(where["repo"], where["i18n"], ref=ref),
            "assets": github_folder(where["repo"], where["assets"], ASSET_FILES, ref=ref)}


def which_side(root: Path):
    for key, where in APPS.items():
        if (root / where["i18n"]).is_dir():
            return key
    return None


def main(argv: list) -> int:
    root = Path(__file__).resolve().parent.parent
    side = which_side(root)
    if side is None:
        print("This repository has no tables of languages.")
        return 2
    other_side = "ios" if side == "android" else "android"
    given = argv[argv.index("--other") + 1] if "--other" in argv and argv.index("--other") + 1 < len(argv) else None
    sibling = Path(given) if given else root.parent / APPS[other_side]["repo"]
    try:
        mine = read_side(root, side)
        if (sibling / APPS[other_side]["i18n"]).is_dir():
            other = read_side(sibling, other_side)
        elif given:
            print(f"{given} has no folder {APPS[other_side]['i18n']}.")
            return 2
        else:
            other = read_github(other_side)
    except (OSError, ValueError, urllib.error.URLError) as why:
        print(f"Could not read the other app: {why}")
        return 2
    sides = {side: mine, other_side: other}
    if not sides["android"]["i18n"] or not sides["ios"]["i18n"]:
        print("A folder of tables of languages is empty.")
        return 1
    problems = compare_all(sides["android"], sides["ios"])
    for line in problems:
        print(line)
    if problems:
        print(f"{len(problems)} difference(s) between the Android app and the iPhone app: change both, or write the difference in docs/PLATFORM_DIFFERENCES.md.")
        return 1
    print(f"OK: {len(sides['android']['examples'])} examples, the catalog, {len(sides['android']['i18n'])} tables of languages and {len(sides['android']['assets'])} files of the settings page agree in both apps.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
