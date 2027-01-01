<!-- =============================================================================
EH3D-IOS-CONTROL
Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/EH3D_BANNER.svg" alt="EH3D-IOS-CONTROL banner" width="100%">
</p>

# 🍎 EH3D-IOS-CONTROL

<p align="center"><a href="README.md">🇺🇸 English</a> | <a href="README_spa.md">🇪🇸 Español</a> | <a href="README_fra.md">🇫🇷 Français</a> | 🇮🇹 <b>Italiano</b> | <a href="README_deu.md">🇩🇪 Deutsch</a> | <a href="README_zho.md">🇨🇳 中文</a> | <a href="README_jpn.md">🇯🇵 日本語</a> | <a href="README_por.md">🇵🇹 Português</a></p>

### L'app iPhone dei programmi EH3D: segue in tempo reale le macchine Bungard dell'officina tramite EH3D-SERVER, le ferma, mostra il lavoro in 2D e 3D e la telecamera della testa di foratura

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Stack-Swift%20%2B%20SwiftUI-F05138.svg" alt="Swift, SwiftUI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Version-0.3.6-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**Verifica di onestà - cosa funziona oggi:** le regole dell'app (leggere ciò che EH3D-SERVER dice di macchine, lavori e testa, la posizione della testa dai passi fatti, la geometria 2D e isometrica, le lingue, i controlli dell'indirizzo e la conservazione della sessione) sono scritte e provate su un computer. Le schermate sono scritte per iPhone nel tema Forge dei programmi EH3D, ma **l'app non è stata eseguita su un iPhone contro un server reale**, l'arresto di emergenza non ha mai fermato una macchina reale e la telecamera non ha mai mostrato una scheda reale.

**La versione 0.3.6 non è stata compilata né provata su un iPhone: sono stati eseguiti solo i controlli Python del repository.**

---

> **Stato di sicurezza:** questa app non è un sistema di sicurezza e non sostituisce l'arresto di emergenza della macchina. Il suo arresto annulla il lavoro in corso tramite il server, che ferma la macchina e spegne i motori; servono la rete e il server funzionanti. Qualsiasi utente collegato può fermare una macchina, anche chi può solo vedere (l'app dà un arresto per confermato solo quando lo dice il server), e nessun lavoro viene avviato dal telefono; la password viene inviata solo a un indirizzo della rete locale o via https, e la sessione è conservata cifrata sul telefono.


## 📋 In breve

| | |
|---|---|
| Versione | `0.3.6` |
| Maturità | Impalcatura |
| Test | 724 metodi di test nel pacchetto Swift, contati nel codice (non compilati né eseguiti per questa versione) |
| Stack tecnologico | Swift, SwiftUI |
| Su hardware reale | Non ancora: l'app non è stata eseguita su un iPhone, contro un server reale né con una macchina; la prima cosa da provare è accedere all'EH3D-SERVER dell'officina. |

**Vai a:** [Panoramica](#-panoramica) · [Architettura](#-architettura) · [Avvio rapido](#-avvio-rapido) · [Test](#-test) · [Struttura](#-struttura-del-repository) · [Correlati](#-progetti-correlati)

## 🚦 Stato del progetto

Ogni riga è una parte di questo repository e il semaforo dice a che punto è oggi. È scritta in base a ciò che il repository può mostrare (test, compilazioni, esecuzioni), non a ciò che è previsto.

🟢 Fatto e verificato · 🟡 Funziona, con limiti noti · 🟠 Fatto a metà o non ancora verificato · 🔴 Non fatto o non funzionante

| Area | Stato | Cosa significa qui |
|---|---|---|
| Software | 🟠 | Le schermate e le regole dell'app sono scritte per iPhone; le regole si compilano e si provano senza telefono. |
| Test | 🟠 | Scritti ma non eseguiti per questa versione; sono test del pacchetto Swift: ciò che dice il server di flotta, lavori e testa, la posizione della testa, la geometria 2D e isometrica, le lingue e i controlli di indirizzo e versione. |
| Monitoraggio | 🟠 | Ogni macchina dell'officina con il suo stato, il lavoro, l'avanzamento, i passi fatti e il tempo restante, letti dal server ogni secondo e mezzo, o subito quando un evento in diretta del server dice che qualcosa è cambiato (ogni tre secondi mentre entrambi i flussi di eventi sono aperti); un avviso quando una macchina attende l'operatore o si ferma. Scritto, non eseguito contro un server reale. |
| Connessione | 🟠 | L'accesso si rinnova da solo nell'ultimo quarto della sua durata, gli accessi aperti si possono elencare e chiudere, i rifiuti del server sono detti in otto lingue dalla stessa tabella di Studio, e il timeout, i nuovi tentativi e una ricerca facoltativa del server sulla rete locale (disattivata per impostazione predefinita) sono impostazioni. Scritto e provato contro un server simulato; non eseguito contro uno reale né su un iPhone. |
| Arresto di emergenza | 🟠 | Un pulsante rosso che chiede due volte e annulla il lavoro in corso tramite il server (una macchina o tutte). Qualsiasi utente collegato, anche chi può solo vedere. Non ha mai fermato una macchina reale e non sostituisce il suo arresto fisico. |
| Preparare lavori | 🟠 | Scegliere foratura, fresatura, entrambe o un programma G-code e il file del telefono; gli utensili del file con il loro conteggio (e il diametro quando il file lo dichiara), disattivare utensili, iniziare da uno; mettere in pausa, annullare e riprendere un lavoro fermato (di qualsiasi tipo) da dove si è fermato, con il file conservato dal server; leggere l'interruttore delle righe `$` di GRBL della macchina. Il server non ha un elenco di file, quindi il file viene inviato dal telefono. Il lavoro viene inviato in attesa: questa app non lo avvia, non lo riprende e non lo conferma mai; lo si fa in EH3D-STUDIO o sul pannello della macchina. Scritto, mai eseguito contro un server o una macchina reali. |
| Visore 2D e 3D | 🟠 | La scheda, i fori (un anello finché non sono forati), i percorsi (tenui finché non sono tagliati) e la testa, in 2D e in una vista isometrica che ruota con il dito; la posizione della testa è una stima dai passi fatti. Provato come geometria, mai visto su un telefono. |
| Telecamera della testa | 🟠 | La telecamera della testa di foratura (EH3D-NODE-BUNGARD-AUX) in MJPEG tramite il server, i suoi giri, la temperatura e l'uscita di protezione, e una misura del tavolo con il laser. Scritto, mai eseguito con un nodo reale. |
| Aggiornamenti | 🟠 | Guarda l'ultima release di questo progetto su GitHub e lo dice con un link; un'app per iPhone non può aggiornarsi da sola fuori dall'App Store, quindi la nuova versione si installa dalla release come sceglie la persona. |
| Macchine dei plugin | 🟠 | La pagina iniziale elenca le macchine laser, pick-and-place, schede, CNC, Gerber, CAM, stampante 3D, visione e CAD del server con un badge SOLO SIMULATORE (nulla è mostrato come provato su hardware), i loro blocchi in rosso, un arresto di emergenza con un tocco e senza domande, lo sblocco solo per gli amministratori (chiesto due volte), la coda di ogni macchina (ogni lavoro mostra un codice breve del suo hash con un badge - non autorizzato, autorizzato o scaduto; un operatore può annullarlo, ma il telefono non lo autorizza né lo avvia mai: lo si fa in EH3D-STUDIO o sul pannello della macchina), i limiti di temperatura di una stampante e, per un amministratore, gli interruttori del server spenti per impostazione predefinita. Scritto e provato contro un server simulato; mai eseguito su un iPhone né con una macchina reale. |
| Impostazioni del server | 🟠 | Una pagina in Altro disegna ogni impostazione e interruttore del server dal suo contratto (185 chiavi in 18 gruppi; lette dal server e, se non è possibile, dalla copia conservata nell'app, in sola lettura): etichetta, aiuto e avviso in otto lingue, il valore in vigore, il valore predefinito con un pulsante per ripristinarlo, se la modifica ha effetto subito o richiede il riavvio e il controllo del suo tipo. Ogni altro accesso (osservatore, operatore) legge la vista leggera dei valori in vigore (`GET /settings/values`, con ETag, così una pagina invariata costa pochi byte) con le etichette della copia, in sola lettura, e viene avvisato quando l'elenco delle impostazioni del server non è la copia dell'app; una chiave che il server non mostra è segnalata come tale. Un amministratore modifica le 46 chiavi che il server cambia mentre è in esecuzione (e `network_open`, che attende un riavvio) e per quelle a rischio gli viene chiesto una seconda volta; le altre 138 sono mostrate con la nota che si impostano in server.cfg; un segreto non viene mai mostrato. Scritta e provata con un server simulato; mai eseguita con uno reale. 11 di quelle impostate in server.cfg (quanto si conservano gli elenchi, ogni quanto si chiede qualcosa, le attività, le soglie di avviso dello stato e le righe di registro del pacchetto di supporto) possono essere scritte dal server da questa pagina finché il suo `settings_write` è attivo: attendono un riavvio e la pagina dice quali sono in attesa. Altri 34 limiti (dimensioni, quantità e tempi, come il corpo più grande o il massimo di attività) si possono solo abbassare: la pagina accetta un valore dal minimo dell'intervallo fino al minore tra il valore in vigore e quello in attesa, dice che alzarlo si fa in `server.cfg` e non offre il valore predefinito se è più alto; il rifiuto `setting_not_stricter` (`422`) ha la sua frase in otto lingue. |
| Nodi pick-and-place | 🟠 | La pagina iniziale elenca, in sola lettura, i nodi di alimentatori e testa delle macchine pick-and-place che il server conserva: tipo, indirizzo e macchina, pronto (verde) o no (rosso) come lo conta il server, lo stato che segnala, l'ultimo errore della sua interrogazione e i numeri dichiarati per ultimi; il token non viene mai letto né mostrato, e i nodi si registrano e si modificano in EH3D-STUDIO. Su una testa che dice che i suoi ugelli non sono confermati come parcheggiati, un operatore può confermarlo dopo averla guardata e aver digitato di nuovo la password. Scritto e provato contro un server simulato; mai eseguito con un vero alimentatore, una vera testa o un vero server. |
| Stampanti 3D | 🟠 | La pagina iniziale elenca, in sola lettura, le stampanti 3D che il server sorveglia: salute, stato, temperature, avanzamento, tempo rimanente, strato e avvisi; ciò che una stampante non ha detto è mostrato come sconosciuto, mai come zero, non si mostra nulla finché il server ha l'elenco spento e non si può inviare nulla a una stampante (il codice di accesso non viene mai letto). Scritto e provato con risposte simulate; mai eseguito con una stampante, un server o un telefono veri. |
| Allegati dei progetti | 🟠 | In Altro si sceglie un file `.eh3d` salvato sul telefono e se ne elencano gli allegati: i testi e le immagini si vedono nell'app, di tutto il resto si può solo salvare una copia, e un programma, uno script, una pagina, un archivio compresso o un file sconosciuto chiede prima conferma. L'HTML e l'SVG non vengono mai disegnati, nulla viene eseguito, un collegamento viene solo scritto, un contenuto che non corrisponde al suo SHA-256 viene rifiutato e il server non viene usato. Limiti: 60000 voci, 1 MiB di testo mostrato, 32 MiB di immagine, 256 MiB di copia. Scritto e provato senza telefono; mai provato su uno. |
| Uso reale | 🔴 | Non ancora: l'app non è stata eseguita su un iPhone, contro un server reale né con una macchina; la prima cosa da provare è accedere all'EH3D-SERVER dell'officina. |
| Documentazione | 🟡 | README in otto lingue, la guida dell'app in 8 lingue e le note dell'API del server che usa. |

## 🎯 Panoramica

* Ogni macchina dell'officina con il suo stato, il lavoro, l'avanzamento, i passi fatti e il tempo restante, letti dal server ogni secondo e mezzo, o subito quando un evento in diretta del server dice che qualcosa è cambiato (ogni tre secondi mentre entrambi i flussi di eventi sono aperti); un avviso quando una macchina attende l'operatore o si ferma. Scritto, non eseguito contro un server reale.
* Un pulsante rosso che chiede due volte e annulla il lavoro in corso tramite il server (una macchina o tutte). Qualsiasi utente collegato, anche chi può solo vedere. Non ha mai fermato una macchina reale e non sostituisce il suo arresto fisico.
* Nessun lavoro viene avviato dal telefono, né dalla sua pagina, né da Prepara, né dalla coda di una macchina (CNC, laser, stampante 3D e le altre): aspetta che una persona lo avvii in EH3D-STUDIO o sul pannello della macchina. Alla fine decide il server; l'arresto, la pausa e l'annullamento restano sul telefono.
* Prima di inviare un lavoro, un riepilogo mostra cosa fa, quanto dura, fin dove arriva ogni asse (la prova a secco del piano esatto fatto dal server) e cosa sembra sbagliato, con Invia in attesa e Annulla; un'impostazione lo disattiva (attivo per impostazione predefinita). Scritto, mai eseguito con un server reale.
* La connessione è dichiarata con onestà: connesso, dati che invecchiano (con la loro età), nessuna connessione dopo due errori di fila, o un indirizzo che risponde a un altro servizio, con un pulsante per riprovare; premendo FERMA senza connessione l'app avverte che il comando potrebbe non arrivare e di usare l'arresto fisico della macchina, e dopo un arresto dice se la macchina lo ha confermato. Scritto, mai eseguito con un server reale.
* Scegliere foratura, fresatura, entrambe o un programma G-code e il file del telefono; gli utensili del file con il loro conteggio (e il diametro quando il file lo dichiara), disattivare utensili, iniziare da uno; mettere in pausa, annullare e riprendere un lavoro fermato (di qualsiasi tipo) da dove si è fermato, con il file conservato dal server; leggere l'interruttore delle righe `$` di GRBL della macchina. Il server non ha un elenco di file, quindi il file viene inviato dal telefono. Il lavoro viene inviato in attesa: questa app non lo avvia, non lo riprende e non lo conferma mai; lo si fa in EH3D-STUDIO o sul pannello della macchina. Scritto, mai eseguito contro un server o una macchina reali. Un file di foratura che non dichiara come sono scritti i numeri non viene indovinato: scegliere il formato nella sua scheda (conservato sul telefono); il rifiuto dice cosa scegliere.
* **Mettere in pausa un lavoro di foratura o fresatura, e il raggio della fresa:** la pausa ferma anche un lavoro di foratura o fresatura, che arriva alla fine del foro o del percorso e attende con la testa lontana; Riprendi, in EH3D-STUDIO o sul pannello della macchina, lo lascia continuare e, con il mandrino fermo, chiede due volte, mai entrambe con un tocco. Un lavoro di fresatura dice quando i percorsi sono spostati del raggio della fresa e avverte quando sono usati come inviati. Provato solo contro un server simulato; non provato su una macchina.
* La scheda, i fori (un anello finché non sono forati), i percorsi (tenui finché non sono tagliati) e la testa, in 2D e in una vista isometrica che ruota con il dito; la posizione della testa è una stima dai passi fatti. Provato come geometria, mai visto su un telefono.
* La telecamera della testa di foratura (EH3D-NODE-BUNGARD-AUX) in MJPEG tramite il server, i suoi giri, la temperatura e l'uscita di protezione, e una misura del tavolo con il laser. Scritto, mai eseguito con un nodo reale.
* Guarda l'ultima release di questo progetto su GitHub e lo dice con un link; un'app per iPhone non può aggiornarsi da sola fuori dall'App Store, quindi la nuova versione si installa dalla release come sceglie la persona.
* Una pagina in Altro disegna ogni impostazione e interruttore del server dal suo contratto (185 chiavi in 18 gruppi; lette dal server e, se non è possibile, dalla copia conservata nell'app, in sola lettura): etichetta, aiuto e avviso in otto lingue, il valore in vigore, il valore predefinito con un pulsante per ripristinarlo, se la modifica ha effetto subito o richiede il riavvio e il controllo del suo tipo. Un amministratore modifica le 46 chiavi che il server cambia mentre è in esecuzione (e `network_open`, che attende un riavvio) e per quelle a rischio gli viene chiesto una seconda volta; le altre 138 sono mostrate con la nota che si impostano in server.cfg; un segreto non viene mai mostrato. Scritta e provata con un server simulato; mai eseguita con uno reale. 11 di quelle impostate in server.cfg (quanto si conservano gli elenchi, ogni quanto si chiede qualcosa, le attività, le soglie di avviso dello stato e le righe di registro del pacchetto di supporto) possono essere scritte dal server da questa pagina finché il suo `settings_write` è attivo: attendono un riavvio e la pagina dice quali sono in attesa. Altri 34 limiti (dimensioni, quantità e tempi, come il corpo più grande o il massimo di attività) si possono solo abbassare: la pagina accetta un valore dal minimo dell'intervallo fino al minore tra il valore in vigore e quello in attesa, dice che alzarlo si fa in `server.cfg` e non offre il valore predefinito se è più alto; il rifiuto `setting_not_stricter` (`422`) ha la sua frase in otto lingue.
* Un file G-code scelto sul telefono si può inviare a una stampante 3D del server: il server lo controlla e lo trattiene in coda finché una persona non lo avvia in EH3D-STUDIO o sul pannello della macchina. Non proposto per una macchina che avvia la coda da sola. Scritto contro un server simulato.
* Un programma scelto sul telefono può essere inviato a una macchina CNC o laser finché il server lo offre (spento di fabbrica): resta trattenuto e nessun telefono può autorizzarlo né avviarlo.
* Un lavoro laser in corso o trattenuto si può regolare dal telefono, finché il server ha la regolazione attiva (spenta per difetto, solo in `server.cfg`), con gli stessi limiti di EH3D-STUDIO: percentuali intere della potenza e della velocità pianificate, dal 10 % al 200 % ed entro i limiti dati dal server (più potenza o una testa più lenta sono ammesse al loro interno). Scritto, mai eseguito con un laser reale.
* La pagina iniziale elenca, in sola lettura, i nodi di alimentatori e testa delle macchine pick-and-place che il server conserva: tipo, indirizzo e macchina, pronto (verde) o no (rosso) come lo conta il server, lo stato che segnala, l'ultimo errore della sua interrogazione e i numeri dichiarati per ultimi; il token non viene mai letto né mostrato, e i nodi si registrano e si modificano in EH3D-STUDIO. Su una testa che dice che i suoi ugelli non sono confermati come parcheggiati, un operatore può confermarlo dopo averla guardata e aver digitato di nuovo la password. Scritto e provato contro un server simulato; mai eseguito con un vero alimentatore, una vera testa o un vero server.
* Revisioni dei progetti (ritirare e ripristinare, per il proprietario del progetto o un amministratore, con conferma; nessun file viene cancellato), i processi pick-and-place e le prove dei materiali del laser conservati dal server (sola lettura), il dosatore e gli attuatori di un nodo testa (fermare e spegnere sono immediati; accendere un'uscita, un impulso, l'innesco o il controllo della testa chiedono ogni volta la password, e il server li rifiuta al telefono finché il suo interruttore `pnp_head_phone_outputs`, spento di serie, non è acceso) e i file `.3mf` di una stampante Bambu Lab letta in rete (elencare e salvare una copia; non si carica, cancella né stampa nulla). Provato solo con risposte simulate, mai su un telefono, un server, una testa o una stampante.
* L'aggiornamento del firmware dei nodi di foratura, per un amministratore finché il server lo tiene attivo: vede i nodi registrati, chiede a uno la versione, sceglie l'immagine e la firma di una versione pubblicata, le fa verificare dal server e conferma proprio quell'immagine digitando di nuovo la password (e il codice in due passaggi), dietro il blocco del telefono. Il nodo si riavvia. Di un nodo raggiunto in HTTPS si confronta e conferma prima l'impronta del certificato, e se ne mostra un altro si avvisa senza mai accettarlo. I nodi si registrano e si revocano in EH3D-STUDIO. Richiede un server che chieda la password per questa azione. Scritto e provato solo con risposte simulate, mai eseguito con un nodo, un server o un telefono reali. (L'app iPhone non è stata compilata.)
* I risultati dei lotti di produzione, in sola lettura: per i progetti conservati sul server, ogni lotto con le unità, quelle non superate e le anomalie. Richiede un server con l'API di fabbricazione; il telefono non importa né modifica nulla. (L'app iPhone non è stata compilata.)
* La pagina iniziale elenca, in sola lettura, le stampanti 3D che il server sorveglia: salute, stato, temperature, avanzamento, tempo rimanente, strato e avvisi; ciò che una stampante non ha detto è mostrato come sconosciuto, mai come zero, non si mostra nulla finché il server ha l'elenco spento e non si può inviare nulla a una stampante (il codice di accesso non viene mai letto). Scritto e provato con risposte simulate; mai eseguito con una stampante, un server o un telefono veri.
* Ogni stampante della pagina iniziale mostra anche, in sola lettura, ciò che dice in parole semplici (una frase breve con quanto è urgente e ogni avviso spiegato) e com'è andata la sua ultima stampa, nella lingua dell'app. Le parole arrivano dal server, che trasforma in parole solo ciò che le stampanti hanno detto; il telefono le legge ad alta voce con la propria voce solo quando la persona lo chiede, non riproduce alcun suono da solo e non invia nulla a una stampante. Un server che non le ha ancora non mostra nulla. Scritto, mai eseguito con una stampante reale.
* In Altro si sceglie un file `.eh3d` salvato sul telefono e se ne elencano gli allegati: i testi e le immagini si vedono nell'app, di tutto il resto si può solo salvare una copia, e un programma, uno script, una pagina, un archivio compresso o un file sconosciuto chiede prima conferma. L'HTML e l'SVG non vengono mai disegnati, nulla viene eseguito, un collegamento viene solo scritto, un contenuto che non corrisponde al suo SHA-256 viene rifiutato e il server non viene usato. Limiti: 60000 voci, 1 MiB di testo mostrato, 32 MiB di immagine, 256 MiB di copia. Scritto e provato senza telefono; mai provato su uno.
* *Altro* > *Avvisi* elenca cosa è successo ai lavori, nella lingua dell'app, e li segna come letti; la schermata principale elenca la versione del firmware di ogni nodo alimentatore, testa e testa di foratura rispetto a quella che il server si aspetta (non offre aggiornamenti). Entrambe le cose richiedono un server che le abbia.
* *Altro* > *Tema* offre i quattro temi di EH3D-STUDIO (Forge, Paper, Neon e Midnight); Forge resta quello predefinito.
* La pagina delle impostazioni ha lo spegnimento dei riscaldatori di una stampante 3D inattiva. Il movimento manuale di una macchina CNC o laser e il colpo di prova seguono l'interruttore del server: finché è spento (il valore predefinito del server) l'app si limita a dirlo.
* I lavori programmati a un orario sono elencati, con il motivo se uno è andato perso, e un operatore può rimuoverne uno (si creano in EH3D-STUDIO; all'ora stabilita il server lo mette soltanto in coda, trattenuto). Lo stato di una stampante Bambu Lab si legge su richiesta, in sola lettura. Provato solo con risposte simulate. Questa parte non è stata compilata né eseguita su un iPhone.

* **Quando qualcosa va storto:** un pulsante tenuto premuto (movimento manuale o colpo di prova) si rilascia quando il dito lo lascia, quando il sistema toglie il tocco e quando l'app lascia lo schermo; l'arresto di un laser usa l'arresto di emergenza del server, con o senza lavoro; una risposta che non è del server conta come errore, anche per un arresto; la sessione ricordata resta finché il server è irraggiungibile all'avvio; la telecamera viene letta con la stessa connessione vincolata di tutto il resto. Scritto senza un Mac: non compilato né provato su un iPhone.

La pagina di una macchina ha anche l'anello di LED della testa (spento e tre livelli) e una scheda Controllo qualità: chiede al server di guardare la scheda con la telecamera della testa di foratura, giudica i fori e i canali fresati e mostra il verdetto grande come un cartello (CONFORME, NON CONFORME o non valutabile) con ciò che è stato trovato, il profilo (standard, passo fine, prototipo) e la calibrazione della scala. Le prime schermate (quella iniziale con il marchio, l'attesa mentre si ripristina la sessione e quella di accesso con le sue icone, l'occhio per la password e la nota su ciò che resta sul telefono) seguono l'aspetto delle altre app della suite.

La pagina di una macchina mostra anche il mandrino della macchina (l’originale o quello con inverter), con i suoi limiti e il numero di giri massimo a cui impostare il nodo; un amministratore lo sceglie e sceglie cosa fa il server con un lavoro che chiede di più (rifiutarlo, oppure lasciarlo passare ridotto al massimo del mandrino). Un lavoro elenca gli eccessi con cui è stato lasciato passare, gli utensili disattivati per lui e i fori o i percorsi già fatti che lascia fuori. La pagina di una macchina libera ha anche Prepara lavoro: si sceglie cosa si fa (foratura, fresatura, entrambe o un programma G-code libero) e il file del telefono; il server lo pianifica, e l’app elenca gli utensili del file con il loro conteggio, permette di disattivare utensili o di iniziare da uno (i precedenti nell’ordine del lavoro vengono omessi) e invia il lavoro in attesa: si avvia in EH3D-STUDIO o sul pannello della macchina, mai dal telefono. Con entrambe si creano due lavori ed entrambi restano in attesa. Un programma G-code si può mettere in pausa, annullare e continuare dalla riga in cui si è fermato; mandrino e refrigerante vengono riaccesi solo se si attiva quell’opzione (disattivata per impostazione predefinita).

Quando un lavoro G-code riprende dopo un arresto, l’app dice prima della conferma che la macchina torna da sola al punto in cui si era fermata e avvia il mandrino se il programma lo aveva acceso; l’interruttore di Prepara riguarda solo il refrigerante. Quando il server non riprende da solo un lavoro fermato, la pagina del lavoro ne conserva il motivo.

La scheda della testa di foratura mostra anche cosa dicono i suoi sensori: com’è andata l’ultima lettura del laser (valida, segnale debole, troppa dispersione, fuori intervallo, guasto del sensore) con la distanza, quanto tempo fa è stata presa e l’offset con cui il laser è stato calibrato; se gli impulsi del sensore di giri sono puliti o disturbati e quanti sono stati scartati come rumore; quanti sensori di temperatura il nodo ha trovato sul filo (e un avviso quando indovina soltanto quale leggere); e la versione del nodo. Un nodo che non lo dice non mostra nulla di questo. Le impostazioni dell’immagine della telecamera, la calibrazione del laser e la scelta del sensore di temperatura si fanno nel pannello del nodo: il server non le inoltra ancora.

## 🧩 Ruolo in EH3D

EH3D-IOS-CONTROL è lo schermo tascabile dell'officina EH3D: parla solo con EH3D-SERVER, che esegue i lavori sulle macchine (tramite EH3D-NODE-BUNGARD) e inoltra la telecamera della testa di foratura (EH3D-NODE-BUNGARD-AUX). I lavori si preparano in EH3D-STUDIO, BUNGARD-GUI o in questa app con Prepara lavoro; questa app li segue e li ferma; non li avvia, non li riprende e non li conferma mai.

## 🏛️ Architettura

<p align="center">
  <img src="images/architecture.svg" alt="Architettura di EH3D-IOS-CONTROL: chi lo usa, che cosa contiene e da che cosa dipende" width="100%">
</p>

Come si incastrano le parti di questo repository: chi lo usa, che cosa contiene e da che cosa dipende. L'immagine è disegnata da `docs/architecture.json` e verificata rispetto al codice.

## 🖼️ Schermate

<p align="center">
  <img src="images/screenshots/app-home.png" alt="app-home" width="30%">
</p>

<p align="center"><em>Le macchine dell'officina: libere, in lavoro e in attesa dell'operatore, con l'arresto di tutte.</em></p>

<p align="center">
  <img src="images/screenshots/app-machine.png" alt="app-machine" width="30%">
</p>

<p align="center"><em>Una macchina: l'arresto, il lavoro in corso e la vista 2D in diretta con la posizione della testa.</em></p>

<p align="center">
  <img src="images/screenshots/app-viewer3d.png" alt="app-viewer3d" width="30%">
</p>

<p align="center"><em>La vista isometrica dello stesso lavoro, ruotata con il dito, e i suoi utensili.</em></p>

<p align="center">
  <img src="images/screenshots/app-head.png" alt="app-head" width="30%">
</p>

<p align="center"><em>La testa di foratura: la telecamera tramite il server, i giri, la temperatura, l'uscita di protezione e la misura del tavolo.</em></p>

<p align="center">
  <img src="images/screenshots/app-jobs.png" alt="app-jobs" width="30%">
</p>

<p align="center"><em>I lavori del server con i loro stati.</em></p>

<p align="center">
  <img src="images/screenshots/app-more.png" alt="app-more" width="30%">
</p>

<p align="center"><em>Altro: la sessione, l'aggiornamento da GitHub, la lingua e l'aiuto.</em></p>

<p align="center"><em>Un disegno delle schermate fatto con le stesse regole e un lavoro di esempio, non una cattura da un telefono: l'app non è stata eseguita su uno.</em></p>

## 🚀 Avvio rapido

Serve un Mac con Xcode 15 o successivo e un EH3D-SERVER in rete.

```bash
swift test                                   # the rules of the app (Eh3dCore)
brew install xcodegen && xcodegen generate   # then open EH3D-IOS-CONTROL.xcodeproj
python -I tools/ci_validate.py
```

Aprire l'app, scrivere l'indirizzo del server (e la porta 18200), premere Connetti e accedere. Un server senza utenti chiede il codice mostrato sulla sua console e crea il primo amministratore.

## 🧪 Test

`swift test` esegue i test del pacchetto Eh3dCore: i lettori del JSON del server (flotta, lavori, testa, misura), la posizione della testa e la geometria delle due viste, il controllo dell'indirizzo, la conservazione cifrata della sessione, il confronto delle versioni e le lingue (le sette tabelle hanno le stesse frasi e ogni frase delle schermate vi compare). Le schermate si compilano con Xcode e non sono coperte dai test. Leggono anche gli esempi di risposte prodotti dai test del server, così una risposta che cambia senza che l'app la segua fa fallire i test. La CI compila anche il target dell'app per il simulatore con XcodeGen e verifica che l'app compilata mostri la versione e il numero di build del progetto; questa compilazione si può verificare solo su GitHub. Le due app per telefono percorrono inoltre gli stessi file di casi (il riepilogo, la connessione, l'arresto, gli avvisi, gli indirizzi e i campi letti), così una non può differire dall'altra senza che un test fallisca. `python -I tools/check_app_parity.py` verifica che gli esempi delle risposte, il catalogo dei rifiuti e le tabelle delle 8 lingue siano gli stessi nelle due app per telefono (solo le frasi di ciò che un sistema fa e l'altro non può fare possono differire, ognuna con il suo motivo), e la CI stampa quanta parte del codice che contiene regole questi test coprono. Un server simulato che sparisce e ritorna (il client parla con un sostituto irraggiungibile, che risponde 503, che risponde come un altro servizio o che rifiuta una sessione vecchia, con un'esecuzione a seme fisso) verifica che l'app dica connesso, dati vecchi, nessuna connessione o server sbagliato al momento giusto, attenda di più tra i tentativi e torni connessa con la prima risposta buona. Non è stato eseguito contro un server reale su un telefono. `python -I tools/sync_settings_contract.py --check` verifica che la copia del contratto delle impostazioni del server (e la tabella delle frasi della sua pagina) sia valida e, con EH3D-SERVER accanto a questo repository, lo stesso file di quello del server; `check_app_parity.py` verifica inoltre che le due app portino la stessa copia e la stessa tabella. Lo stesso controllo scrive in `ContractHash.swift` lo SHA-256 della copia e lo verifica; l'app lo confronta con il `contract_hash` che dà il server, così può segnalare quando l'elenco delle impostazioni del server non è la sua copia. Risposte simulate e ostili dell'elenco delle stampanti 3D (`printer_cases.json`, condiviso dalle due app) verificano che lo sconosciuto resti sconosciuto, che un elenco spento non mostri nulla e che l'app non abbia alcuna richiesta che possa inviare qualcosa a una stampante. Verifica anche che un ordine che muove una macchina sia inviato una sola volta, che nulla parta da dati vecchi, che un ordine senza risposta dica che può essere arrivato e che un piano arrivato tardi sia scartato. La CI lo esegue con `--against-server`, che fallisce quando il server ha un'impostazione, un avviso o un codice di rifiuto che l'app non ha copiato. L'attivazione dei backup del server richiede di nuovo la password e, con l'accesso in due passaggi, un codice.

## 🏗️ Compilazione e rilascio

La versione vive in `eh3d.project.json` e in `project.yml`, e ogni versione ha la sua voce in [CHANGELOG.md](CHANGELOG.md). L'app si compila e si firma con Xcode su un Mac con l'account Apple del manutentore; una release su GitHub porta il sorgente e, quando è stato costruito, l'archivio dell'app.

## 📂 Struttura del repository

<p align="center">
  <img src="images/repository-structure.svg" alt="Struttura del repository EH3D-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Versione testuale dell'albero</summary>

```text
EH3D-IOS-CONTROL/
├── Sources/Eh3dCore/
│   ├── Models.swift Prepare.swift Geometry.swift     ciò che dice il server; le regole del disegno
│   ├── Eh3dApi.swift Connection.swift                il client dell'API e la connessione
│   ├── ServerEndpoint.swift SessionVault.swift       i controlli dell'indirizzo e la sessione cifrata
│   ├── Tr.swift ServerErrors.swift Resources/        le 8 lingue, i testi dei rifiuti
│   ├── SettingsContract.swift                        le impostazioni dal contratto
│   └── MjpegParser.swift Trust.swift Support.swift   il flusso della telecamera, i pin, i pezzi piccoli
├── App/
│   ├── Eh3dApp.swift AppModel.swift                  l'app e il suo stato
│   ├── RootView.swift HomeView.swift                 accesso, macchine, macchina, lavori
│   ├── Viewers.swift MoreView.swift Theme.swift      le viste 2D e 3D, altro, il tema Forge
│   ├── SettingsView.swift                            la pagina delle impostazioni del server
│   ├── PrepareView.swift                             la pagina che prepara un lavoro
│   ├── QualityView.swift SpindleView.swift           l'anello di LED, il controllo qualità e il mandrino
│   └── Platform/                                     il portachiavi e i pin dei certificati
├── Tests/                                            i test del pacchetto
├── Package.swift                                     il pacchetto Swift
├── project.yml                                       il progetto Xcode
├── docs/                                             le sorgenti delle immagini
├── tools/                                            i controlli della CI
├── images/                                           banner e immagini del README
├── .github/                                          workflow di CI
├── eh3d.project.json                                 manifesto: versione, ruolo, maturità
├── CHANGELOG.md                                      cosa è cambiato in ogni versione
├── SECURITY.md SUPPORT.md                            segnalare una vulnerabilità, chiedere
├── CONTRIBUTING.md                                   come contribuire
├── CODE_OF_CONDUCT.md                                il codice di condotta
└── LICENSE                                           la licenza
```

</details>

## 🗺️ Roadmap e limiti noti

**Limiti noti oggi**

* L'app non è stata eseguita su un iPhone, contro un server reale né con una macchina.
* La posizione della testa è una stima dai passi fatti; il server non riporta la posizione reale della macchina.
* L'arresto di emergenza passa per il server e la rete: non è un arresto fisico.
* La telecamera non ha mai mostrato un'immagine reale e la misura del tavolo non è mai stata presa con un laser reale.

**Prossimi passi**

* Accedere all'EH3D-SERVER dell'officina e seguire un lavoro reale.
* Mostrare la posizione vera della testa quando il server la riporterà.
* Gli avvisi funzionano solo con l'app in vista: iOS non permette a un'app di interrogare il server in background a un ritmo utile, quindi una macchina che attende l'operatore viene segnalata solo all'apertura dell'app. Il codice degli avvisi con l'app chiusa (tramite il servizio push del server e Firebase) è scritto e spento: richiede il progetto Firebase del proprietario e la chiave push del suo account sviluppatore Apple e non è stato provato.
* Scegliere il file tra quelli conservati sul server invece che dal telefono (il server non ha ancora un elenco di file).

## 🌍 Lingue

Il README esiste in inglese, spagnolo, francese, italiano, tedesco, cinese, giapponese e portoghese europeo. L'app stessa parla le stesse otto lingue (quelle dei programmi EH3D sul computer); una frase che una lingua non ha viene mostrata in inglese.

| Codice | Lingua | Codice | Lingua | Codice | Lingua | Codice | Lingua |
|---|---|---|---|---|---|---|---|
| `en` | English | `es` | Español | `it` | Italiano | `de` | Deutsch |
| `fr` | Français | `pt` | Português | `zh` | 中文 | `ja` | 日本語 |

## 🔗 Progetti correlati

* [EH3D-SERVER](https://github.com/JuanenRac/EH3D-SERVER): il centro della famiglia EH3D: esegue i lavori sulle macchine e dà a questa app tutto ciò che mostra
* [EH3D-STUDIO](https://github.com/JuanenRac/EH3D-STUDIO): le pagine dove si aggiungono le macchine e si preparano i lavori
* [EH3D-BUNGARD-GUI](https://github.com/JuanenRac/EH3D-BUNGARD-GUI): il programma del computer che prepara i lavori di foratura e fresatura e li esegue
* [EH3D-NODE-BUNGARD-AUX](https://github.com/JuanenRac/EH3D-NODE-BUNGARD-AUX): il nodo della testa di foratura: la telecamera, il laser e i sensori che mostra questa app
* [EH3D-ANDROID-CONTROL](https://github.com/JuanenRac/EH3D-ANDROID-CONTROL): le app Android e iPhone sono gemelle: stesse regole e stesse schermate

## 📚 Documentazione

* [L'API del server](https://github.com/JuanenRac/EH3D-SERVER/blob/main/docs/API.md): ciò che questa app legge e chiede.
* [Differenze tra le app Android e iPhone](docs/PLATFORM_DIFFERENCES.md): ciò che il sistema costringe a essere diverso.
* [Registro delle modifiche](CHANGELOG.md)

## 🤝 Contribuire e comunità

* Prima di una pull request eseguire `swift test` e `python -I tools/ci_validate.py`: entrambi devono passare. Vedere [CONTRIBUTING.md](CONTRIBUTING.md) e il [codice di condotta](CODE_OF_CONDUCT.md).
* Ogni testo mostrato dall'app è nelle tabelle di `Sources/Eh3dCore/Resources/i18n` in tutte le 8 lingue; un test le mantiene complete.
* Segnalare una vulnerabilità in privato: [SECURITY.md](SECURITY.md). Domande, idee e segnalazioni: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTORE

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENZA

Software: GPL-3.0-or-later. Vedi [LICENSE](LICENSE). I progetti hardware della suite usano la CERN OHL-S.
