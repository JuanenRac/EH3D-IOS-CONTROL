<!-- =============================================================================
EH3D-IOS-CONTROL
Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/EH3D_BANNER.svg" alt="EH3D-IOS-CONTROL banner" width="100%">
</p>

# 🍎 EH3D-IOS-CONTROL

<p align="center"><a href="README.md">🇺🇸 English</a> | <a href="README_spa.md">🇪🇸 Español</a> | <a href="README_fra.md">🇫🇷 Français</a> | <a href="README_ita.md">🇮🇹 Italiano</a> | 🇩🇪 <b>Deutsch</b> | <a href="README_zho.md">🇨🇳 中文</a> | <a href="README_jpn.md">🇯🇵 日本語</a> | <a href="README_por.md">🇵🇹 Português</a></p>

### Die iPhone-App der EH3D-Programme: Sie verfolgt die Bungard-Maschinen der Werkstatt in Echtzeit über EH3D-SERVER, hält sie an, zeigt den Auftrag in 2D und 3D und die Kamera des Bohrkopfes

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Stack-Swift%20%2B%20SwiftUI-F05138.svg" alt="Swift, SwiftUI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Version-0.3.6-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**Ehrlichkeits-Check - was heute wirklich läuft:** Die Regeln der App (lesen, was EH3D-SERVER über Maschinen, Aufträge und Bohrkopf sagt, die Position des Kopfes aus den erledigten Schritten, die 2D- und isometrische Geometrie, die Sprachen, die Adressprüfungen und das Behalten der Sitzung) sind geschrieben und auf einem Computer getestet. Die Bildschirme sind für iPhone im Forge-Design der EH3D-Programme geschrieben, aber **die App wurde auf einem iPhone nie gegen einen echten Server ausgeführt**, der Not-Halt hat nie eine echte Maschine angehalten und die Kamera nie eine echte Platine gezeigt.

**Version 0.3.6 wurde weder kompiliert noch auf einem iPhone ausprobiert: Ausgeführt wurden nur die Python-Prüfungen des Repositorys.**

---

> **Sicherheitsstatus:** Diese App ist kein Sicherheitssystem und ersetzt nicht den Not-Halt der Maschine. Ihr Stopp bricht den laufenden Auftrag über den Server ab, der die Maschine anhält und die Antriebe abschaltet; Netz und Server müssen funktionieren. Jeder angemeldete Benutzer kann eine Maschine stoppen, auch wer nur zusehen darf (die App nennt einen Stopp erst bestätigt, wenn der Server es sagt), und vom Telefon aus wird kein Auftrag gestartet; das Passwort wird nur an eine Adresse im lokalen Netz oder über https gesendet, und die Sitzung wird verschlüsselt auf dem Telefon gehalten.


## 📋 Auf einen Blick

| | |
|---|---|
| Version | `0.3.6` |
| Reifegrad | Gerüst |
| Tests | 723 Testmethoden im Swift-Paket, im Quelltext gezählt (für diese Version weder kompiliert noch ausgeführt) |
| Technologie-Stack | Swift, SwiftUI |
| Auf echter Hardware | Noch nicht: Die App wurde nicht auf einem iPhone, gegen einen echten Server oder mit einer Maschine ausgeführt; als Erstes ist die Anmeldung am EH3D-SERVER der Werkstatt zu versuchen. |

**Springe zu:** [Überblick](#-überblick) · [Architektur](#-architektur) · [Schnellstart](#-schnellstart) · [Tests](#-tests) · [Struktur](#-struktur-des-repositorys) · [Verwandte](#-verwandte-projekte)

## 🚦 Projektstatus

Jede Zeile ist ein Teil dieses Repositorys, und die Ampel sagt, wie weit er heute ist. Sie beruht auf dem, was das Repository zeigen kann (Tests, Builds, Läufe), nicht auf dem, was geplant ist.

🟢 Fertig und überprüft · 🟡 Funktioniert, mit bekannten Grenzen · 🟠 Teilweise fertig oder noch nicht überprüft · 🔴 Nicht gemacht oder funktioniert nicht

| Bereich | Stand | Was das hier bedeutet |
|---|---|---|
| Software | 🟠 | Die Bildschirme und die Regeln der App sind für iPhone geschrieben; die Regeln werden ohne Telefon gebaut und getestet. |
| Tests | 🟠 | Geschrieben, aber für diese Version nicht ausgeführt; es sind Tests des Swift-Pakets: was der Server über Flotte, Aufträge und Kopf sagt, die Position des Kopfes, die 2D- und isometrische Geometrie, die Sprachen und die Adress- und Versionsprüfungen. |
| Überwachung | 🟠 | Jede Maschine der Werkstatt mit Zustand, Auftrag, Fortschritt, erledigten Schritten und Restzeit, alle anderthalb Sekunden vom Server gelesen, oder sofort, wenn ein Live-Ereignis des Servers eine Änderung meldet (alle drei Sekunden, solange beide Ereignisströme offen sind); eine Meldung, wenn eine Maschine auf den Bediener wartet oder stoppt. Geschrieben, nicht gegen einen echten Server ausgeführt. |
| Verbindung | 🟠 | Die Anmeldung wird im letzten Viertel ihrer Lebensdauer von selbst erneuert, die offenen Anmeldungen lassen sich auflisten und schließen, die Ablehnungen des Servers werden in acht Sprachen aus derselben Tabelle wie in Studio genannt, und Zeitlimit, Wiederholungen und eine optionale Suche nach dem Server im lokalen Netz (standardmäßig aus) sind Einstellungen. Geschrieben und gegen einen simulierten Server getestet; nicht gegen einen echten Server und nicht auf einem iPhone ausgeführt. |
| Not-Halt | 🟠 | Ein roter Knopf, der zweimal fragt und den laufenden Auftrag über den Server abbricht (eine Maschine oder alle). Jeder angemeldete Benutzer, auch wer nur zusehen darf. Er hat nie eine echte Maschine angehalten und ersetzt nicht deren physischen Stopp. |
| Aufträge vorbereiten | 🟠 | Bohren, Fräsen, beides oder ein G-Code-Programm und die Datei vom Telefon wählen; die Werkzeuge der Datei mit Anzahl (und Durchmesser, wenn die Datei ihn angibt), Werkzeuge abschalten, bei einem Werkzeug beginnen; ein G-Code-Programm pausieren, abbrechen und einen angehaltenen Auftrag (jeder Art) dort fortsetzen, wo er angehalten wurde, mit der vom Server gespeicherten Datei; den Schalter für die `$`-Zeilen von GRBL der Maschine lesen. Der Server hat keine Dateiliste, deshalb wird die Datei vom Telefon gesendet. Der Auftrag wird zurückgehalten gesendet: Diese App startet ihn nie, setzt ihn nie fort und bestätigt ihn nie; das geschieht in EH3D-STUDIO oder am Bedienfeld der Maschine. Geschrieben, nie gegen einen echten Server oder eine echte Maschine gelaufen. |
| 2D- und 3D-Ansicht | 🟠 | Platine, Löcher (ein Ring bis zum Bohren), Bahnen (blass bis zum Fräsen) und Kopf, in 2D und in einer isometrischen Ansicht, die sich mit dem Finger dreht; die Position des Kopfes ist eine Schätzung aus den erledigten Schritten. Als Geometrie getestet, nie auf einem Telefon gesehen. |
| Kamera des Kopfes | 🟠 | Die Kamera des Bohrkopfes (EH3D-NODE-BUNGARD-AUX) als MJPEG über den Server, ihre Drehzahl, Temperatur und der Schutzausgang sowie eine Tischmessung mit dem Laser. Geschrieben, nie mit einem echten Knoten ausgeführt. |
| Updates | 🟠 | Sie sucht die neueste Release dieses Projekts auf GitHub und sagt es mit einem Link; eine iPhone-App kann sich außerhalb des App Stores nicht selbst aktualisieren, die neue Version wird also aus der Release installiert, wie die Person es wählt. |
| Maschinen der Plugins | 🟠 | Die Startseite listet die Laser-, Bestückungs-, Platinen-, CNC-, Gerber-, CAM-, 3D-Drucker-, Vision- und CAD-Maschinen des Servers mit einem Abzeichen NUR SIMULATOR (nichts wird als auf Hardware bewährt gezeigt), ihre Verriegelungen in Rot, einen Not-Halt mit einer Berührung und ohne Rückfrage, das Lösen einer Verriegelung nur für Administratoren (zweimal bestätigt), die Warteschlange jeder Maschine (jeder Auftrag zeigt einen kurzen Code seines Hashs mit einem Abzeichen - nicht autorisiert, autorisiert oder abgelaufen; ein Bediener kann ihn abbrechen, aber das Telefon autorisiert und startet ihn nie: das geschieht in EH3D-STUDIO oder am Bedienfeld der Maschine), die Temperaturgrenzen eines Druckers und für Administratoren die Schalter des Servers, die standardmäßig aus sind. Geschrieben und gegen einen simulierten Server getestet; nie auf einem iPhone oder mit einer echten Maschine gelaufen. |
| Einstellungen des Servers | 🟠 | Eine Seite unter Mehr zeichnet jede Einstellung und jeden Schalter des Servers aus seinem Vertrag (185 Schlüssel in 18 Gruppen; vom Server gelesen und, wenn das nicht geht, aus der in der App gespeicherten Kopie, nur lesbar): Bezeichnung, Hilfe und Warnung in acht Sprachen, den gültigen Wert, den Standardwert mit einer Schaltfläche zum Wiederherstellen, ob eine Änderung sofort wirkt oder einen Neustart braucht, und das Bedienelement seines Typs. Jeder andere Zugang (Betrachter, Bediener) liest die leichte Ansicht der gültigen Werte (`GET /settings/values`, mit ETag, damit eine unveränderte Seite nur wenige Bytes kostet) mit den Bezeichnungen der Kopie, nur lesbar, und wird gewarnt, wenn die Einstellungsliste des Servers nicht die Kopie der App ist; ein Schlüssel, den der Server nicht zeigt, wird als solcher markiert. Ein Administrator ändert die 46 Schlüssel, die der Server im Betrieb ändert (und `network_open`, der auf einen Neustart wartet), und wird bei riskanten ein zweites Mal gefragt; die übrigen 138 werden mit dem Hinweis angezeigt, dass sie in server.cfg gesetzt werden; ein Geheimnis wird nie angezeigt. Geschrieben und gegen einen simulierten Server getestet; nie gegen einen echten gelaufen. 11 der in server.cfg gesetzten (wie lange Listen aufbewahrt werden, wie oft etwas abgefragt wird, die Aufgaben, die Warnschwellen des Zustands und die Protokollzeilen des Supportpakets) kann der Server von dieser Seite aus schreiben, solange sein `settings_write` an ist: Sie warten auf einen Neustart, und die Seite nennt die wartenden. Weitere 34 Grenzwerte (Größen, Anzahlen und Zeiten, etwa der größte Rumpf oder die meisten Aufgaben) lassen sich nur senken: Die Seite nimmt einen Wert vom Minimum des Bereichs bis zum kleineren aus dem geltenden und dem wartenden Wert an, sagt, dass das Erhöhen in `server.cfg` geschieht, und bietet den Standardwert nicht an, wenn er höher ist; die Ablehnung `setting_not_stricter` (`422`) hat ihren Satz in acht Sprachen. |
| Pick-and-Place-Knoten | 🟠 | Die Startseite listet die Zuführungs- und Kopfknoten der Pick-and-Place-Maschinen, die der Server führt, nur lesend auf: Art, Adresse und Maschine, bereit (grün) oder nicht (rot), wie der Server es zählt, den gemeldeten Zustand, den letzten Fehler der Abfrage und die zuletzt gemeldeten Zahlen; das Token wird nie gelesen oder angezeigt, und die Knoten werden in EH3D-STUDIO eingetragen und geändert. Bei einem Kopf, der meldet, dass seine Düsen nicht als geparkt bestätigt sind, kann ein Bediener dies bestätigen, nachdem er den Kopf angesehen und das Passwort erneut eingegeben hat. Geschrieben und gegen einen simulierten Server getestet; nie mit einer echten Zuführung, einem echten Kopf oder Server ausgeführt. |
| 3D-Drucker | 🟠 | Die Startseite listet, nur lesend, die 3D-Drucker auf, die der Server beobachtet: Erreichbarkeit, Zustand, Temperaturen, Fortschritt, Restzeit, Schicht und Meldungen; was ein Drucker nicht gesagt hat, wird als unbekannt gezeigt, nie als null, solange die Liste auf dem Server ausgeschaltet ist, wird nichts gezeigt, und an einen Drucker kann nichts gesendet werden (der Zugangscode wird nie gelesen). Geschrieben und gegen simulierte Antworten getestet; nie mit einem echten Drucker, Server oder Telefon ausgeführt. |
| Projektanhänge | 🟠 | Unter Mehr wird eine auf dem Telefon gespeicherte `.eh3d`-Datei gewählt und ihre Anhänge werden aufgelistet: Texte und Bilder werden in der App angezeigt, alles andere kann nur als Kopie gespeichert werden, und bei einem Programm, Skript, einer Seite, einem Archiv oder einer unbekannten Datei wird vorher gefragt. HTML und SVG werden nie dargestellt, nichts wird ausgeführt, ein Link wird nur ausgeschrieben, ein Inhalt, der nicht zu seiner SHA-256 passt, wird abgelehnt, und der Server wird nicht verwendet. Grenzen: 60000 Einträge, 1 MiB angezeigter Text, 32 MiB Bild, 256 MiB Kopie. Geschrieben und ohne Telefon getestet; nie auf einem Telefon ausprobiert. |
| Echter Einsatz | 🔴 | Noch nicht: Die App wurde nicht auf einem iPhone, gegen einen echten Server oder mit einer Maschine ausgeführt; als Erstes ist die Anmeldung am EH3D-SERVER der Werkstatt zu versuchen. |
| Dokumentation | 🟡 | README in acht Sprachen, die Hilfe der App in 8 Sprachen und die Hinweise zur verwendeten Server-API. |

## 🎯 Überblick

* Jede Maschine der Werkstatt mit Zustand, Auftrag, Fortschritt, erledigten Schritten und Restzeit, alle anderthalb Sekunden vom Server gelesen, oder sofort, wenn ein Live-Ereignis des Servers eine Änderung meldet (alle drei Sekunden, solange beide Ereignisströme offen sind); eine Meldung, wenn eine Maschine auf den Bediener wartet oder stoppt. Geschrieben, nicht gegen einen echten Server ausgeführt.
* Ein roter Knopf, der zweimal fragt und den laufenden Auftrag über den Server abbricht (eine Maschine oder alle). Jeder angemeldete Benutzer, auch wer nur zusehen darf. Er hat nie eine echte Maschine angehalten und ersetzt nicht deren physischen Stopp.
* Vom Telefon aus wird kein Auftrag gestartet, weder von seiner Seite noch von Vorbereiten noch aus der Warteschlange einer Maschine (CNC, Laser, 3D-Drucker und die anderen): Er wartet, bis eine Person ihn in EH3D-STUDIO oder am Bedienfeld der Maschine startet. Am Ende entscheidet der Server; Stoppen, Pausieren und Abbrechen bleiben auf dem Telefon.
* Vor dem Senden eines Auftrags zeigt eine Zusammenfassung, was er tut, wie lange er dauert, wie weit jede Achse fährt (der Trockenlauf des genauen Plans, den der Server gemacht hat) und was falsch aussieht, mit Zurückgehalten senden und Abbrechen; eine Einstellung schaltet sie ab (standardmäßig an). Geschrieben, nie mit einem echten Server ausgeführt.
* Die Verbindung wird ehrlich gemeldet: verbunden, alternde Daten (mit ihrem Alter), keine Verbindung nach zwei Fehlern in Folge oder eine Adresse, unter der ein anderer Dienst antwortet, mit einer Taste zum erneuten Versuch; beim Drücken von ANHALTEN ohne Verbindung warnt die App, dass der Befehl nicht ankommen könnte und der physische Stopp der Maschine zu benutzen ist, und nach einem Stopp sagt sie, ob die Maschine ihn bestätigt hat. Geschrieben, nie mit einem echten Server ausgeführt.
* Bohren, Fräsen, beides oder ein G-Code-Programm und die Datei vom Telefon wählen; die Werkzeuge der Datei mit Anzahl (und Durchmesser, wenn die Datei ihn angibt), Werkzeuge abschalten, bei einem Werkzeug beginnen; ein G-Code-Programm pausieren, abbrechen und einen angehaltenen Auftrag (jeder Art) dort fortsetzen, wo er angehalten wurde, mit der vom Server gespeicherten Datei; den Schalter für die `$`-Zeilen von GRBL der Maschine lesen. Der Server hat keine Dateiliste, deshalb wird die Datei vom Telefon gesendet. Der Auftrag wird zurückgehalten gesendet: Diese App startet ihn nie, setzt ihn nie fort und bestätigt ihn nie; das geschieht in EH3D-STUDIO oder am Bedienfeld der Maschine. Geschrieben, nie gegen einen echten Server oder eine echte Maschine gelaufen. Eine Bohrdatei, die ihre Zahlenschreibweise nicht angibt, wird nicht geraten: wählen Sie das Format auf ihrer Karte (auf dem Telefon gespeichert); die Ablehnung sagt, was zu wählen ist.
* **Bohr- oder Fräsauftrag anhalten und Fräserradius:** Pausieren hält auch einen Bohr- oder Fräsauftrag an, der bis zum Ende seiner Bohrung oder seines Wegs läuft und mit freiem Kopf wartet; Fortsetzen (in EH3D-STUDIO oder am Bedienfeld der Maschine) lässt ihn weiterlaufen, und bei stehender Spindel fragt er zweimal, nie beides mit einem Tippen. Ein Fräsauftrag sagt, wann seine Wege um den Fräserradius versetzt sind, und warnt, wenn sie wie gesendet verwendet werden. Nur gegen einen simulierten Server getestet; nicht an einer Maschine erprobt.
* Platine, Löcher (ein Ring bis zum Bohren), Bahnen (blass bis zum Fräsen) und Kopf, in 2D und in einer isometrischen Ansicht, die sich mit dem Finger dreht; die Position des Kopfes ist eine Schätzung aus den erledigten Schritten. Als Geometrie getestet, nie auf einem Telefon gesehen.
* Die Kamera des Bohrkopfes (EH3D-NODE-BUNGARD-AUX) als MJPEG über den Server, ihre Drehzahl, Temperatur und der Schutzausgang sowie eine Tischmessung mit dem Laser. Geschrieben, nie mit einem echten Knoten ausgeführt.
* Sie sucht die neueste Release dieses Projekts auf GitHub und sagt es mit einem Link; eine iPhone-App kann sich außerhalb des App Stores nicht selbst aktualisieren, die neue Version wird also aus der Release installiert, wie die Person es wählt.
* Eine Seite unter Mehr zeichnet jede Einstellung und jeden Schalter des Servers aus seinem Vertrag (185 Schlüssel in 18 Gruppen; vom Server gelesen und, wenn das nicht geht, aus der in der App gespeicherten Kopie, nur lesbar): Bezeichnung, Hilfe und Warnung in acht Sprachen, den gültigen Wert, den Standardwert mit einer Schaltfläche zum Wiederherstellen, ob eine Änderung sofort wirkt oder einen Neustart braucht, und das Bedienelement seines Typs. Ein Administrator ändert die 46 Schlüssel, die der Server im Betrieb ändert (und `network_open`, der auf einen Neustart wartet), und wird bei riskanten ein zweites Mal gefragt; die übrigen 138 werden mit dem Hinweis angezeigt, dass sie in server.cfg gesetzt werden; ein Geheimnis wird nie angezeigt. Geschrieben und gegen einen simulierten Server getestet; nie gegen einen echten gelaufen. 11 der in server.cfg gesetzten (wie lange Listen aufbewahrt werden, wie oft etwas abgefragt wird, die Aufgaben, die Warnschwellen des Zustands und die Protokollzeilen des Supportpakets) kann der Server von dieser Seite aus schreiben, solange sein `settings_write` an ist: Sie warten auf einen Neustart, und die Seite nennt die wartenden. Weitere 34 Grenzwerte (Größen, Anzahlen und Zeiten, etwa der größte Rumpf oder die meisten Aufgaben) lassen sich nur senken: Die Seite nimmt einen Wert vom Minimum des Bereichs bis zum kleineren aus dem geltenden und dem wartenden Wert an, sagt, dass das Erhöhen in `server.cfg` geschieht, und bietet den Standardwert nicht an, wenn er höher ist; die Ablehnung `setting_not_stricter` (`422`) hat ihren Satz in acht Sprachen.
* Eine auf dem Telefon gewählte G-Code-Datei kann an einen 3D-Drucker des Servers gesendet werden: Der Server prüft sie und hält sie in der Warteschlange fest, bis eine Person sie in EH3D-STUDIO oder am Bedienfeld der Maschine startet. Nicht für eine Maschine, die ihre Warteschlange selbst startet. Gegen einen simulierten Server geschrieben.
* Ein auf dem Telefon gewähltes Programm kann an eine CNC- oder Lasermaschine gesendet werden, solange der Server es anbietet (ab Werk aus): Es bleibt zurückgehalten, und kein Telefon kann es freigeben oder starten.
* Ein laufender oder angehaltener Laserauftrag lässt sich vom Telefon anpassen, solange der Server die Anpassung eingeschaltet hat (standardmäßig aus, nur in `server.cfg`), mit denselben Grenzen wie EH3D-STUDIO: ganze Prozent der geplanten Leistung und Geschwindigkeit, von 10 % bis 200 % und innerhalb der Grenzen des Servers (mehr Leistung oder ein langsamerer Kopf sind dort erlaubt). Geschrieben, nie mit einem echten Laser ausgeführt.
* Die Startseite listet die Zuführungs- und Kopfknoten der Pick-and-Place-Maschinen, die der Server führt, nur lesend auf: Art, Adresse und Maschine, bereit (grün) oder nicht (rot), wie der Server es zählt, den gemeldeten Zustand, den letzten Fehler der Abfrage und die zuletzt gemeldeten Zahlen; das Token wird nie gelesen oder angezeigt, und die Knoten werden in EH3D-STUDIO eingetragen und geändert. Bei einem Kopf, der meldet, dass seine Düsen nicht als geparkt bestätigt sind, kann ein Bediener dies bestätigen, nachdem er den Kopf angesehen und das Passwort erneut eingegeben hat. Geschrieben und gegen einen simulierten Server getestet; nie mit einer echten Zuführung, einem echten Kopf oder Server ausgeführt.
* Projektrevisionen (zurückziehen und wiederherstellen, für den Eigentümer des Projekts oder einen Administrator, mit Rückfrage; keine Datei wird gelöscht), die auf dem Server gespeicherten Pick-and-Place-Prozesse und Laser-Materialtests (nur Lesen), Dosierer und Aktoren eines Kopfknotens (Stoppen und Ausschalten wirken sofort; das Einschalten eines Ausgangs, ein Impuls, das Vorfüllen oder die Kopfprüfung verlangen jedes Mal das Passwort, und der Server verweigert sie dem Telefon, solange sein Schalter `pnp_head_phone_outputs` (ab Werk aus) nicht eingeschaltet ist) und die `.3mf`-Dateien eines über das Netz gelesenen Bambu-Lab-Druckers (auflisten und eine Kopie speichern; nichts wird hochgeladen, gelöscht oder gedruckt). Nur gegen simulierte Antworten getestet, nie auf einem Telefon, Server, Kopf oder Drucker.
* Die Firmware-Aktualisierung der Bohrknoten, für einen Administrator, solange der Server sie eingeschaltet hat: registrierte Knoten ansehen, einen nach seiner Version fragen, Abbild und Signatur einer veröffentlichten Version wählen, vom Server prüfen lassen und genau dieses Abbild mit erneut eingegebenem Passwort (und Zwei-Schritte-Code) hinter der Telefonsperre bestätigen. Der Knoten startet neu. Bei einem per HTTPS erreichten Knoten wird zuerst der Fingerabdruck des Zertifikats verglichen und bestätigt; zeigt er ein anderes, wird gewarnt und nie akzeptiert. Knoten werden in EH3D-STUDIO registriert und widerrufen. Braucht einen Server, der bei dieser Aktion nach dem Passwort fragt. Geschrieben und nur gegen simulierte Antworten getestet, nie mit einem echten Knoten, Server oder Telefon ausgeführt. (Die iPhone-App wurde nicht kompiliert.)
* Die Ergebnisse der Fertigungslose, nur lesend: für die auf dem Server gespeicherten Projekte jedes Los mit seinen Einheiten, den nicht bestandenen und seinen Vorfällen. Erfordert einen Server mit der Fertigungs-API; das Telefon importiert und ändert nichts. (Die iPhone-App wurde nicht kompiliert.)
* Die Startseite listet, nur lesend, die 3D-Drucker auf, die der Server beobachtet: Erreichbarkeit, Zustand, Temperaturen, Fortschritt, Restzeit, Schicht und Meldungen; was ein Drucker nicht gesagt hat, wird als unbekannt gezeigt, nie als null, solange die Liste auf dem Server ausgeschaltet ist, wird nichts gezeigt, und an einen Drucker kann nichts gesendet werden (der Zugangscode wird nie gelesen). Geschrieben und gegen simulierte Antworten getestet; nie mit einem echten Drucker, Server oder Telefon ausgeführt.
* Jeder Drucker der Startseite zeigt außerdem, nur lesend, was er in einfachen Worten sagt (ein kurzer Satz mit der Dringlichkeit und jede Meldung erklärt) und wie seine letzten Drucke verlaufen sind, in der Sprache der App. Die Worte kommen vom Server, der nur in Worte fasst, was die Drucker gesagt haben; das Telefon liest sie nur auf Wunsch mit der eigenen Stimme vor, spielt von sich aus keinen Ton und sendet nichts an einen Drucker. Ein Server, der sie noch nicht hat, zeigt nichts. Geschrieben, nie mit einem echten Drucker ausgeführt.
* Unter Mehr wird eine auf dem Telefon gespeicherte `.eh3d`-Datei gewählt und ihre Anhänge werden aufgelistet: Texte und Bilder werden in der App angezeigt, alles andere kann nur als Kopie gespeichert werden, und bei einem Programm, Skript, einer Seite, einem Archiv oder einer unbekannten Datei wird vorher gefragt. HTML und SVG werden nie dargestellt, nichts wird ausgeführt, ein Link wird nur ausgeschrieben, ein Inhalt, der nicht zu seiner SHA-256 passt, wird abgelehnt, und der Server wird nicht verwendet. Grenzen: 60000 Einträge, 1 MiB angezeigter Text, 32 MiB Bild, 256 MiB Kopie. Geschrieben und ohne Telefon getestet; nie auf einem Telefon ausprobiert.
* *Mehr* > *Hinweise* listet in der Sprache der App auf, was mit den Aufträgen geschehen ist, und markiert sie als gelesen; der Hauptbildschirm listet die Firmware-Version jedes Zuführer-, Kopf- und Bohrkopfknotens neben der vom Server erwarteten auf (ein Update wird nicht angeboten). Beides braucht einen Server, der es hat.
* *Mehr* > *Design* bietet die vier Designs von EH3D-STUDIO (Forge, Paper, Neon und Midnight); Forge bleibt die Voreinstellung.
* Die Einstellungsseite hat die Abschaltung der Heizungen eines untätigen 3D-Druckers. Das Verfahren einer CNC- oder Lasermaschine von Hand und der Testschuss folgen dem Schalter des Servers: Solange er aus ist (Voreinstellung des Servers), sagt die App nur das.
* Die für eine Uhrzeit geplanten Aufträge werden aufgelistet, mit dem Grund, falls einer verpasst wurde, und ein Bediener kann einen entfernen (angelegt werden sie in EH3D-STUDIO; zur eingestellten Zeit reiht der Server den Auftrag nur angehalten ein). Der Zustand eines Bambu-Lab-Druckers wird auf Anforderung gelesen, nur lesend. Nur gegen simulierte Antworten getestet. Dieser Teil wurde nicht kompiliert und nicht auf einem iPhone ausgeführt.

* **Wenn etwas schiefgeht:** Eine gehaltene Taste (Handverfahren oder Testschuss) lässt los, wenn der Finger sie verlässt, wenn das System die Berührung wegnimmt und wenn die App den Bildschirm verlässt; der Stopp eines Lasers nutzt den Not-Halt des Servers, mit oder ohne Auftrag; eine Antwort, die nicht vom Server kommt, gilt als Fehler, auch bei einem Stopp; eine gemerkte Sitzung bleibt erhalten, solange der Server beim Start nicht erreichbar ist; die Kamera wird über dieselbe gepinnte Verbindung gelesen wie alles andere. Ohne Mac geschrieben: nicht kompiliert und nicht auf einem iPhone ausprobiert.

Die Seite einer Maschine hat außerdem den LED-Ring des Kopfes (aus und drei Stufen) und eine Karte Qualitätsprüfung: Sie lässt den Server die Platine mit der Kamera des Bohrkopfes ansehen, beurteilt die Bohrungen und die gefrästen Kanäle und zeigt das Urteil so groß wie ein Schild (IN ORDNUNG, NICHT IN ORDNUNG oder nicht beurteilbar) mit den Befunden, dem Profil (Standard, Feinraster, Prototyp) und der Kalibrierung des Maßstabs. Die ersten Bildschirme (der Startbildschirm mit dem Zeichen, das Warten beim Wiederherstellen der Sitzung und die Anmeldung mit ihren Symbolen, dem Auge für das Passwort und dem Hinweis, was auf dem Telefon bleibt) folgen dem Aussehen der anderen Apps der Suite.

Die Seite einer Maschine zeigt außerdem die Spindel der Maschine (die originale oder die mit Frequenzumrichter), mit ihren Grenzen und der Höchstdrehzahl, auf die der Knoten eingestellt sein soll; ein Administrator wählt sie und wählt, was der Server mit einem Auftrag tut, der mehr verlangt (ablehnen oder auf das Maximum der Spindel gekürzt durchlassen). Ein Auftrag listet die Überschreitungen, mit denen er durchgelassen wurde, die für ihn abgeschalteten Werkzeuge und die schon erledigten Löcher oder Pfade, die er auslässt. Die Seite einer freien Maschine hat außerdem Auftrag vorbereiten: Man wählt, was gemacht wird (Bohren, Fräsen, beides oder ein freies G-Code-Programm), und die Datei vom Telefon; der Server plant sie, und die App listet die Werkzeuge der Datei mit ihrer Anzahl, lässt Werkzeuge abschalten oder bei einem beginnen (die davor liegenden in der Reihenfolge des Auftrags werden ausgelassen) und sendet den Auftrag zurückgehalten: Er wird in EH3D-STUDIO oder am Bedienfeld der Maschine gestartet, nie vom Telefon aus. Bei beidem entstehen zwei Aufträge, und beide bleiben zurückgehalten. Ein G-Code-Programm lässt sich pausieren, abbrechen und ab der Zeile fortsetzen, an der es angehalten wurde; Spindel und Kühlmittel werden nur wieder eingeschaltet, wenn man diese Option aktiviert (standardmäßig aus).

Geht ein G-Code-Auftrag nach einem Halt weiter, sagt die App vor der Bestätigung, dass die Maschine selbst zur Haltestelle zurückfährt und die Spindel startet, wenn das Programm sie eingeschaltet hatte; der Schalter unter Vorbereiten gilt nur für das Kühlmittel. Setzt der Server einen angehaltenen Auftrag nicht selbst fort, behält die Seite des Auftrags den Grund.

Die Karte des Bohrkopfs zeigt außerdem, was seine Sensoren melden: wie die letzte Messung des Lasers verlief (gültig, schwaches Signal, zu große Streuung, außerhalb des Bereichs, Sensorfehler) mit der Entfernung, wie lange sie her ist und mit welchem Versatz der Laser kalibriert wurde; ob die Impulse des Drehzahlsensors sauber oder verrauscht sind und wie viele als Rauschen verworfen wurden; wie viele Temperatursensoren der Knoten am Draht gefunden hat (und eine Warnung, wenn er nur rät, welchen er lesen soll); und die Version des Knotens. Ein Knoten, der das nicht meldet, zeigt davon nichts. Die Einstellungen des Kamerabilds, die Kalibrierung des Lasers und die Wahl des Temperatursensors erfolgen im Panel des Knotens: Der Server reicht sie noch nicht weiter.

## 🧩 Rolle in EH3D

EH3D-IOS-CONTROL ist der Taschenbildschirm der EH3D-Werkstatt: Sie spricht nur mit EH3D-SERVER, der die Aufträge auf den Maschinen ausführt (über EH3D-NODE-BUNGARD) und die Kamera des Bohrkopfes (EH3D-NODE-BUNGARD-AUX) weiterreicht. Aufträge werden in EH3D-STUDIO, BUNGARD-GUI oder in dieser App mit Auftrag vorbereiten vorbereitet; diese App verfolgt sie und hält sie an; sie startet sie nie, setzt sie nie fort und bestätigt sie nie.

## 🏛️ Architektur

<p align="center">
  <img src="images/architecture.svg" alt="Architektur von EH3D-IOS-CONTROL: wer es nutzt, was es enthält und wovon es abhängt" width="100%">
</p>

Wie die Teile dieses Repositorys zusammenpassen: wer es nutzt, was es enthält und wovon es abhängt. Das Bild wird aus `docs/architecture.json` gezeichnet und gegen den Code geprüft.

## 🖼️ Screenshots

<p align="center">
  <img src="images/screenshots/app-home.png" alt="app-home" width="30%">
</p>

<p align="center"><em>Die Maschinen der Werkstatt: frei, arbeitend und auf den Bediener wartend, mit dem Stopp aller.</em></p>

<p align="center">
  <img src="images/screenshots/app-machine.png" alt="app-machine" width="30%">
</p>

<p align="center"><em>Eine Maschine: der Stopp, der laufende Auftrag und die 2D-Live-Ansicht mit der Position des Kopfes.</em></p>

<p align="center">
  <img src="images/screenshots/app-viewer3d.png" alt="app-viewer3d" width="30%">
</p>

<p align="center"><em>Die isometrische Ansicht desselben Auftrags, mit dem Finger gedreht, und seine Werkzeuge.</em></p>

<p align="center">
  <img src="images/screenshots/app-head.png" alt="app-head" width="30%">
</p>

<p align="center"><em>Der Bohrkopf: die Kamera über den Server, Drehzahl, Temperatur, der Schutzausgang und die Tischmessung.</em></p>

<p align="center">
  <img src="images/screenshots/app-jobs.png" alt="app-jobs" width="30%">
</p>

<p align="center"><em>Die Aufträge des Servers mit ihren Zuständen.</em></p>

<p align="center">
  <img src="images/screenshots/app-more.png" alt="app-more" width="30%">
</p>

<p align="center"><em>Mehr: die Sitzung, das Update von GitHub, die Sprache und die Hilfe.</em></p>

<p align="center"><em>Eine Zeichnung der Bildschirme mit denselben Regeln und einem Beispielauftrag, keine Aufnahme von einem Telefon: Die App wurde auf keinem ausgeführt.</em></p>

## 🚀 Schnellstart

Sie brauchen einen Mac mit Xcode 15 oder neuer und einen EH3D-SERVER im Netz.

```bash
swift test                                   # the rules of the app (Eh3dCore)
brew install xcodegen && xcodegen generate   # then open EH3D-IOS-CONTROL.xcodeproj
python -I tools/ci_validate.py
```

App öffnen, die Adresse des Servers (und Port 18200) eingeben, Verbinden drücken und anmelden. Ein Server ohne Benutzer verlangt den Einrichtungscode von seiner Konsole und legt den ersten Administrator an.

## 🧪 Tests

`swift test` führt die Tests des Pakets Eh3dCore aus: die Leser des Server-JSON (Flotte, Aufträge, Kopf, Messung), die Position des Kopfes und die Geometrie der beiden Ansichten, die Adressprüfung, die verschlüsselte Sitzungsspeicherung, der Versionsvergleich und die Sprachen (die sieben Tabellen haben dieselben Sätze, und jeder Satz der Bildschirme steht darin). Die Bildschirme werden mit Xcode gebaut und nicht von Tests abgedeckt. Sie lesen auch die Beispiele der Antworten, die die Tests des Servers erzeugen; eine Antwort, die sich ändert, ohne dass die App folgt, schlägt hier fehl. Die CI baut außerdem das App-Target für den Simulator mit XcodeGen und prüft, dass die gebaute App die Version und die Build-Nummer des Projekts zeigt; dieser Build lässt sich nur auf GitHub prüfen. Beide Handy-Apps durchlaufen außerdem dieselben Falldateien (die Zusammenfassung, die Verbindung, den Stopp, die Hinweise, die Adressen und die gelesenen Felder), sodass sich die eine nicht von der anderen unterscheiden kann, ohne dass ein Test fehlschlägt. `python -I tools/check_app_parity.py` prüft, dass die Beispiele der Antworten, der Katalog der Ablehnungen und die Tabellen der 8 Sprachen in beiden Handy-Apps gleich sind (nur die Sätze dessen, was ein System kann und das andere nicht, dürfen abweichen, jeder mit seinem Grund), und die CI gibt aus, wie viel vom Code mit Regeln diese Tests abdecken. Ein simulierter Server, der verschwindet und zurückkommt (der Client spricht mit einem Ersatz, der nicht erreichbar ist, 503 antwortet, als anderer Dienst antwortet oder eine alte Sitzung ablehnt, mit einem Lauf mit festem Startwert), prüft, dass die App im richtigen Moment verbunden, veraltet, keine Verbindung oder falscher Server sagt, zwischen den Wiederholungen länger wartet und mit der ersten guten Antwort wieder verbunden ist. Er ist nicht gegen einen echten Server auf einem Telefon gelaufen. `python -I tools/sync_settings_contract.py --check` prüft, dass die Kopie des Einstellungsvertrags des Servers (und die Tabelle der Sätze seiner Seite) gültig ist und, wenn EH3D-SERVER neben diesem Repository liegt, dieselbe Datei wie die des Servers; `check_app_parity.py` prüft außerdem, dass beide Apps dieselbe Kopie und dieselbe Tabelle tragen. Dieselbe Prüfung schreibt den SHA-256 der Kopie nach `ContractHash.swift` und prüft ihn; die App vergleicht ihn mit dem `contract_hash` des Servers und kann so melden, wenn die Einstellungsliste des Servers nicht ihre Kopie ist. Simulierte und feindliche Antworten der Liste der 3D-Drucker (`printer_cases.json`, von beiden Apps geteilt) prüfen, dass Unbekanntes unbekannt bleibt, dass eine ausgeschaltete Liste nichts zeigt und dass die App keine Anfrage hat, die einem Drucker etwas senden könnte. Geprüft wird auch, dass ein Befehl, der eine Maschine bewegt, nur einmal gesendet wird, dass von veralteten Daten aus nichts startet, dass ein Befehl ohne Antwort als vielleicht angekommen gemeldet wird und dass ein verspäteter Plan verworfen wird. Die CI führt es mit `--against-server` aus: Das schlägt fehl, wenn der Server eine Einstellung, eine Warnung oder einen Ablehnungscode hat, den die App nicht kopiert hat. Beim Einschalten der Sicherungen des Servers werden erneut das Passwort und bei Anmeldung in zwei Schritten ein Code verlangt.

## 🏗️ Build und Veröffentlichung

Die Version steht in `eh3d.project.json` und in `project.yml`, und jede Version hat ihren Eintrag in [CHANGELOG.md](CHANGELOG.md). Die App wird mit Xcode auf einem Mac mit dem eigenen Apple-Konto des Maintainers gebaut und signiert; eine Release auf GitHub enthält den Quelltext und, wenn gebaut, das Archiv der App.

## 📂 Struktur des Repositorys

<p align="center">
  <img src="images/repository-structure.svg" alt="Struktur des Repositorys EH3D-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Textversion des Baums</summary>

```text
EH3D-IOS-CONTROL/
├── Sources/Eh3dCore/
│   ├── Models.swift Prepare.swift Geometry.swift     was der Server sagt; die Zeichenregeln
│   ├── Eh3dApi.swift Connection.swift                der API-Client und die Verbindung
│   ├── ServerEndpoint.swift SessionVault.swift       die Adressprüfungen und die verschlüsselte Sitzung
│   ├── Tr.swift ServerErrors.swift Resources/        die 8 Sprachen, die Ablehnungstexte
│   ├── SettingsContract.swift                        Servereinstellungen aus dem Vertrag
│   └── MjpegParser.swift Trust.swift Support.swift   der Kamerastrom, die Pins, die kleinen Teile
├── App/
│   ├── Eh3dApp.swift AppModel.swift                  die App und ihr Zustand
│   ├── RootView.swift HomeView.swift                 Anmeldung, Maschinen, Maschine, Aufträge
│   ├── Viewers.swift MoreView.swift Theme.swift      die 2D- und 3D-Ansichten, Mehr, das Forge-Design
│   ├── SettingsView.swift                            die Seite mit den Einstellungen des Servers
│   ├── PrepareView.swift                             die Seite, die einen Auftrag vorbereitet
│   ├── QualityView.swift SpindleView.swift           der LED-Ring, die Qualitätsprüfung und die Spindel
│   └── Platform/                                     der Schlüsselbund und die Zertifikat-Pins
├── Tests/                                            die Tests des Pakets
├── Package.swift                                     das Swift-Paket
├── project.yml                                       das Xcode-Projekt
├── docs/                                             die Bildquellen
├── tools/                                            die CI-Prüfungen
├── images/                                           Banner und Bilder des README
├── .github/                                          CI-Workflow
├── eh3d.project.json                                 Manifest: Version, Rolle, Reife
├── CHANGELOG.md                                      was sich in jeder Version geändert hat
├── SECURITY.md SUPPORT.md                            Schwachstelle melden, fragen
├── CONTRIBUTING.md                                   wie man beiträgt
├── CODE_OF_CONDUCT.md                                der Verhaltenskodex
└── LICENSE                                           die Lizenz
```

</details>

## 🗺️ Roadmap und bekannte Grenzen

**Bekannte Grenzen heute**

* Die App wurde nicht auf einem iPhone, gegen einen echten Server oder mit einer Maschine ausgeführt.
* Die Position des Kopfes ist eine Schätzung aus den erledigten Schritten; der Server meldet nicht die echte Position der Maschine.
* Der Not-Halt läuft über Server und Netz: Er ist kein physischer Stopp.
* Die Kamera hat nie ein echtes Bild gezeigt, und die Tischmessung wurde nie mit einem echten Laser genommen.

**Als Nächstes**

* Sich am EH3D-SERVER der Werkstatt anmelden und einen echten Auftrag verfolgen.
* Die wahre Position des Kopfes zeigen, sobald der Server sie meldet.
* Hinweise funktionieren nur, solange die App sichtbar ist: iOS erlaubt einer App nicht, den Server im Hintergrund in sinnvollem Takt abzufragen; eine Maschine, die auf den Bediener wartet, wird also erst beim Öffnen der App gemeldet. Der Code für Hinweise bei geschlossener App (über den Push-Dienst des Servers und Firebase) ist geschrieben und aus: Er braucht das Firebase-Projekt des Eigentümers und den Push-Schlüssel seines Apple-Entwicklerkontos und wurde nicht erprobt.
* Die Datei aus den auf dem Server gespeicherten wählen statt vom Telefon (der Server hat noch keine Dateiliste).

## 🌍 Sprachen

Das README gibt es auf Englisch, Spanisch, Französisch, Italienisch, Deutsch, Chinesisch, Japanisch und europäischem Portugiesisch. Die App selbst spricht dieselben acht Sprachen (die der EH3D-Programme auf dem Computer); ein Satz, den eine Sprache nicht hat, erscheint auf Englisch.

| Code | Sprache | Code | Sprache | Code | Sprache | Code | Sprache |
|---|---|---|---|---|---|---|---|
| `en` | English | `es` | Español | `it` | Italiano | `de` | Deutsch |
| `fr` | Français | `pt` | Português | `zh` | 中文 | `ja` | 日本語 |

## 🔗 Verwandte Projekte

* [EH3D-SERVER](https://github.com/JuanenRac/EH3D-SERVER): das Zentrum der EH3D-Familie: Es führt die Aufträge auf den Maschinen aus und liefert dieser App alles, was sie zeigt
* [EH3D-STUDIO](https://github.com/JuanenRac/EH3D-STUDIO): die Seiten, auf denen Maschinen hinzugefügt und Aufträge vorbereitet werden
* [EH3D-BUNGARD-GUI](https://github.com/JuanenRac/EH3D-BUNGARD-GUI): das Programm am Computer, das Bohr- und Fräsaufträge vorbereitet und ausführt
* [EH3D-NODE-BUNGARD-AUX](https://github.com/JuanenRac/EH3D-NODE-BUNGARD-AUX): der Knoten des Bohrkopfes: Kamera, Laser und Sensoren, die diese App zeigt
* [EH3D-ANDROID-CONTROL](https://github.com/JuanenRac/EH3D-ANDROID-CONTROL): die Android- und die iPhone-App sind Zwillinge: dieselben Regeln und dieselben Bildschirme

## 📚 Dokumentation

* [Die API des Servers](https://github.com/JuanenRac/EH3D-SERVER/blob/main/docs/API.md): was diese App liest und anfordert.
* [Unterschiede zwischen den Apps für Android und iPhone](docs/PLATFORM_DIFFERENCES.md): was das System erzwingt, anders zu sein.
* [Änderungsprotokoll](CHANGELOG.md)

## 🤝 Mitwirken und Community

* Vor einem Pull-Request `swift test` und `python -I tools/ci_validate.py` ausführen: beide müssen bestehen. Siehe [CONTRIBUTING.md](CONTRIBUTING.md) und den [Verhaltenskodex](CODE_OF_CONDUCT.md).
* Jeder Text der App steht in den Tabellen unter `Sources/Eh3dCore/Resources/i18n` in allen 8 Sprachen; ein Test hält sie vollständig.
* Eine Sicherheitslücke privat melden: [SECURITY.md](SECURITY.md). Fragen, Ideen und Meldungen: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTOR

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LIZENZ

Software: GPL-3.0-or-later. Siehe [LICENSE](LICENSE). Die Hardware-Entwürfe der Suite verwenden die CERN OHL-S.
