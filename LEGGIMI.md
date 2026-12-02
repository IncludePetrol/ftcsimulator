# FTC Simulator · BIOBUZZ 2026-2027 · documentazione tecnica

Di Andrea Parolini.

Programma Godot 4.6 per imparare a pilotare lo **StarterBot goBILDA** sul campo **BIOBUZZ**
prima di usare il robot vero. Logica di guida identica a `GuidaRobot.java`.

## Avvio

1. Apri Godot 4.6.2 (`F:\Download\Godot_v4.6.2-stable_win64.exe`) → *Importa* → scegli `project.godot` in questa cartella.
2. Premi **F5**.

Da riga di comando: `Godot_v4.6.2-stable_win64.exe --path "C:\Users\andre\Desktop\SImulatore FTC\SimulatoreFTC"`

## Comandi

La mappa completa (PlayStation, Xbox, Nintendo, tastiera) e il ragionamento dietro sono nel
[README](README.md#-comandi). In breve: la guida resta quella di `GuidaRobot.java` (stick + L2/R2), uguale nelle tre modalità:
stick SX avanti/indietro e curva, con Y al centro la X ruota sul posto; stick DX sempre rotazione sul posto; il pick up
è un interruttore su ✕/A (un solo tasto: alla pressione il simulatore manda "A" o "B" alla logica Java, che
resta identica); ◯/B tenuto espelle; □/X volano; △/Y vista; **L1 = Gecko laterali accese/spente**, **R1 tenuto = tira**.
Croce direzionale e stick premuti: pannelli, linea di mira, postazione, zoom, ricentra.

### Controller
- Database SDL di Godot: pulsanti per **posizione** (quello in basso è ✕ / A / B-Nintendo). Etichette a schermo
  secondo il controller riconosciuto. Grilletti digitali (ZL/ZR Switch) letti come 0/1.
- Più controller collegati: comanda quello usato per ultimo; collegamento/scollegamento a caldo.
- Menu → **Comandi**: ogni comando si cambia da solo (clic sul tasto, poi il tasto nuovo; se era già usato i due
  si scambiano), oppure con l'**Assistente controller** che li chiede tutti. La mappa del controller si salva per
  modello (GUID) in `user://controller.cfg`, i tasti della tastiera (fisici) in `user://comandi.cfg`.
  Esc, F1-F5, F11 e 1 2 3 sono fissi. Per aggiornare il database SDL basta mettere `gamecontrollerdb.txt` in
  `user://` o accanto all'eseguibile.

### Grafica
Quattro livelli: **Minima** (mezza risoluzione FSR, niente ombre/effetti, LOD aggressivi, fisica 120 Hz),
**Bassa** (70% FSR, FXAA, niente ombre dinamiche ma ombra di contatto sotto il robot, fisica 120 Hz), **Media**,
**Alta**. Al primo avvio su grafica integrata (Apple, Intel, AMD integrata) parte in Bassa.
Misure (`tests/fps_check.gd`, partita in vista pilota): RTX 3050 portatile Minima 445 · Bassa 243 · Media 107 ·
Alta 63 fps; Intel UHD integrata Minima 94 · Bassa 59 · Media 15 fps.

## Cosa c'è dentro

| File | Cosa fa |
|---|---|
| `scripts/drive_logic.gd` | Replica esatta di `GuidaRobot.java` (deadzone, modalità, rampe, mix, telemetria). Script puro. |
| `scripts/robot.gd` | Fisica: RigidBody3D (Jolt) a 240 Hz, 6 ruote a raycast su foam, motori 5203 19.2:1, catena, stress catena. |
| `scripts/robot_cad.gd` | Modello CAD del robot, ruote/rulli animati, collisioni del telaio, intake delle POLLEN. |
| `scripts/field.gd` | Campo BIOBUZZ dal CAD AndyMark am-5850, collisioni, POLLEN e NECTAR. |
| `scripts/sfide.gd` | Guida libera, Raccolta 2:00, Percorso (porte di coni attorno alla HIVE), Partita (30 s AUTO + 2:00). |
| `scripts/ui/` | Driver Hub, HUD, controller, menu e parametri (tutto in italiano). |
| `scripts/audio_robot.gd` | Suoni sintetizzati: motori, rullo, urti, rottura catena. |
| `Parametri.prepara_audio()` | Bus audio, uno per volume del menu: Master ← Musica, Master ← Effetti ← Palestra (riverbero) ← Motori. Slider 0..1, guadagno al quadrato. |
| `scripts/parametri.gd` | Costanti Java + taratura, salvate in `user://parametri.cfg`; record in `user://record.cfg`. |

### Fisica (riassunto)
- Pareti di collisione sulla **faccia interna** del perimetro misurata sul CAD (±1,7913 m, non i 72 in nominali):
  prima palline e robot entravano ~4 cm dentro le pareti visibili. Contatti anticipati di Jolt a 1 cm (con 2 cm
  le palline lanciate rimbalzavano fuori dalla CELL).

- **Dal CAD dello StarterBot** (`3200-2627-0003.step`): per lato motore → ingranaggi 30T:30T → ruota
  posteriore → catena 10T-10T → ruota centrale (Hogback). Le **omni sono davanti** e **non hanno
  pignone**: girano libere. Le piastre drop-center da 2 mm le tengono 2 mm più alte.
- Massa stimata dal CAD **6,49 kg** (volumi × densità + batteria + Control Hub); il parametro MASSA è 7 kg.
  Baricentro dal CAD, quasi sull'asse centrale: il robot dondola in frenata.
- Motore DC: `coppia = T_stall · (p − ω/ω_free)`, T_stall = 2,45 N·m, 312 RPM; in FLOAT a p = 0 nessuna coppia.
- Attrito con il foam risolto a impulsi con cerchio d'attrito: Hogback μ ≈ 1, omni μ laterale 0,07.
- **Catena**: si rompe solo se la potenza sale da 0 a 100% in meno di `TEMPO_MIN_CATENA` (0,5 s),
  cioè se si abbassa `ACCEL_TIME` sotto 0,5 s o si disattiva la rampa. Con `ACCEL_TIME` = 2 s non si rompe
  mai, neanche negli urti. A catena rotta la ruota centrale di quel lato va in folle: il robot tira da una parte.
  Collaudo: 2,0 s e 0,6 s intatta; 0,4 s e senza rampa rotta.
- **Rotazione e slittamento**: le gomme non sono un vincolo rigido. La forza laterale delle Hogback cresce con
  l'angolo di deriva (`DERIVA_RUOTE` = 2,0/rad × carico, saturata a μ·N con μ = `ATTRITO_ROTAZIONE`), quindi
  anche una piccola differenza di potenza tra i due lati fa girare il robot, come nel robot vero. Le omni hanno
  solo la resistenza viscosa dei rullini. Il robot gira a circa metà della velocità "senza slittamenti", tipico
  di un 6 ruote a slittamento. Taratura: in SLOW, stick tutto a sinistra e poco avanti, cronometrare un giro
  completo col robot vero e regolare `DERIVA_RUOTE` (più bassa = gira più facilmente).
- **Urti**: il telaio è un corpo rigido Jolt con massa, inerzia e baricentro reali. L'urto genera un impulso
  nel punto di contatto: un colpo fuori asse fa ruotare il robot, contrastato dall'attrito laterale delle
  Hogback sul foam; i motori continuano a spingere e le ruote slittano. Collaudo a ~1 m/s: parete presa a 25°
  → il robot ruota di 18° e si allinea al muro; FLOWER preso con un angolo → 16°; parete frontale → 0°.
  Rimbalzo ~0,05 m/s.
- POLLEN: 2,8 in (71 mm) come da manuale; capacità **4** (scelta del team), si scaricano fermandosi nella
  propria LOADING ZONE o col lanciatore. Le **Gecko 72 mm** agli angoli (servo goBILDA Speed) girano quando le
  accendi con L1 e convogliano verso la bocca le POLLEN che arrivano di lato (presa larga quanto il robot).
- Espulsione e lancio fanno nascere la pallina solo se c'è spazio libero (niente compenetrazioni contro i muri). Capacità 0 = infinita, dal menu Parametri. I **NECTAR non si
  possono raccogliere** (l'intake prende solo POLLEN), si possono solo spingere.
- **Lanciatore**, meccanica dal CAD: l'intake davanti spinge la POLLEN sul fondo verso il centro; lì passa
  sotto il volano (Hogback 96 mm, luce 75 mm sulla lamiera: la palla da 71 mm viene pizzicata), che la spinge
  sulla lamiera curva che si impenna verso il **retro**. La POLLEN esce **dal retro del robot**, dietro la torre,
  a ~22 cm da terra, quasi verticale. Il video goBILDA *StarterBot BIOBUZZ Match* lo conferma e dà un angolo
  d'uscita di ~**71°** (sul CAD l'ultimo tratto della rampa è a 65° e ancora in curva). Velocità
  `LANCIO_VELOCITA` = 5,8 m/s: col retro verso il lato aperto della CELL entra da 0,95 a 1,25 m.
  Il REV Control Hub è montato come nel video: in verticale sul fianco destro della torre, LED in alto. ⚠ Nel CAD il motore del volano è un 5203 da
  312 RPM, che darebbe solo ~1 m/s: nel video lo StarterBot segna, quindi il motore vero è più veloce. Va tarata.
- **HIVE**: celle in policarbonato trasparente; i corpi di collisione seguono davvero la rotazione (dopo un TIP
  le palline cadono, e si può tirare nella nuova cella in alto dall'altro lato). Ruotano attorno al perno; si ribaltano quando nella CELL in alto c'è un peso ≥ 7,5 POLLEN
  (1 NECTAR = 1,67 POLLEN). Valori dalla 2026-2027 *Event Field Setup Guide*: 7 POLLEN non ribaltano, 8 sì;
  3 NECTAR + 2 POLLEN no, 3 NECTAR + 3 POLLEN sì (tutti e 4 i casi verificati in `tests/sim_check2.gd`).
  Il manuale (TU01) dice solo «when enough SCORING ELEMENTS are LAUNCHED into the CELL».

### Punteggio (Competition Manual sez. 10.5, Tabella 10-2)

| Azione | AUTO | TeleOp |
|---|---|---|
| LEAVE (non tocca più la parete a fine AUTO) | 3 | – |
| PARK (almeno in parte nella LOADING ZONE) | 5 | 5 |
| HIVE TIP | 20 | 20 |
| POLLEN/NECTAR rimasti nella CELL in alto (a fine partita) | – | 2 |
| Bonus NECTAR più in basso in un FLOWER | – | 5 |
| POLLEN/NECTAR in un FLOWER posseduto (NECTAR più in alto) | – | 2 |
| POLLEN/NECTAR nel GARDEN | – | 1 |

RP: SWARM (LEAVE + PARK ≥ 16), POLLINATOR 1 (≥ 4 TIP), POLLINATOR 2 (≥ 7 TIP), vittoria 3, pareggio 1.
La **Partita** è solo TeleOp (2:00, parte al primo movimento): l'autonomo non si gioca, quindi niente LEAVE/PARK
in AUTO. I risultati di Raccolta, Percorso e Partita vanno nella **classifica** locale (`user://classifica.cfg`,
nome del pilota dal menu). Il pannello «Punteggio» mostra il punteggio provvisorio di entrambe le alleanze in ogni sfida; nella Partita
la valutazione finale si fa a elementi fermi, 2,5 s dopo la fine. A ogni TIP la tua alleanza mette in campo
uno dei 5 NECTAR della ALLIANCE AREA (nella LOADING ZONE); a 60 s dalla fine entrano tutti i rimanenti.

## Interfaccia
- Stile squadrato e font Chakra Petch (SIL OFL 1.1, `assets/font/`): tema comune in `scripts/ui/stile.gd`.
- Logo (monogramma): disegnato in `scripts/ui/loghi.gd`; `icon.png`, `icon.ico` e `assets/icone/` ne sono le
  esportazioni.
- Nei menu il tasto in basso del controller conferma e quello a destra torna indietro (`Parametri._tasti_menu_controller`).
- Musica: `scripts/musica.gd` suona i brani di `assets/musica/` e della cartella musica dell'utente.

## Classifica online (Firebase, piano gratuito Spark)
- Progetto Firebase `ftcsimulator-biobuzz` (Firestore a Milano, `europe-west8`), accesso **anonimo**.
- Dati: `sfide/{raccolta|percorso|partita}/voci/{uid}` = `{nome, valore, data, versione}`: un documento per
  computer e per sfida. Regole in `firebase/firestore.rules`: lettura libera; scrive solo il proprietario,
  valori plausibili (raccolta 0-300, percorso 3-3600 s, partita 0-1000), solo miglioramenti, niente cancellazioni.
- Il client (`scripts/classifica_online.gd`, autoload `ClassificaOnline`) usa le API REST con `HTTPRequest`:
  `accounts:signUp` la prima volta, poi il refresh token salvato in `user://online.cfg`; i risultati non inviati
  restano in coda e si ritentano.
- Pubblicare nuove regole: `npx firebase-tools deploy --only firestore --project ftcsimulator-biobuzz`
  dalla cartella `firebase/`. Cancellare una voce: `npx firebase-tools firestore:delete sfide/<sfida>/voci/<uid>`.

## Aggiornamento automatico (release di GitHub)
- `scripts/aggiornamento.gd` (autoload `Aggiornamento`) all'avvio chiede a GitHub l'ultima release, al massimo
  una volta all'ora per computer (GitHub accetta 60 richieste all'ora per indirizzo IP, e in un laboratorio i PC
  escono dallo stesso indirizzo). Se la release e' piu' nuova, il menu principale la propone con le novita'
  (`scripts/ui/finestra_aggiornamento.gd`): *Aggiorna ora*, *Piu' tardi*, *Salta questa versione*.
- **Windows, gioco installato col setup** (accanto all'exe c'è `unins000.exe`): scarica `FTCSimulator_Setup.exe`, lo controlla,
  rinomina l'exe in uso in `.old` e avvia il setup con `/VERYSILENT /AVVIA=1`: il setup scrive il nuovo exe, aggiorna la voce
  in *App installate* e riapre il gioco; se fallisce rimette l'exe di prima.
- **Windows, exe portatile**: scarica il nuovo exe accanto a quello in uso (`.new`), controlla dimensione e SHA-256 dati da GitHub,
  rinomina l'exe in uso in `.old` (Windows lo permette mentre gira), mette il nuovo al suo posto, lo avvia e si
  chiude; la nuova versione cancella il `.old`. Cartella protetta, Mac o gioco avviato dall'editor: si apre la
  pagina della release. Menu → *Aggiornamenti*: controllo all'avvio si'/no e *Controlla ora*.
- **Per ogni release**: la versione si cambia solo in `project.godot` (`application/config/version`; l'exe e l'app
  per Mac la prendono da li'), il tag e' `v` + versione, i file si chiamano sempre `FTCSimulator_Setup.exe`,
  `FTCSimulator_Windows.exe` e `FTCSimulator_macOS.zip`. Le note sotto `## Novita' della ...` sono quelle che si vedono nella finestra.
- Prova senza pubblicare: due export (versione vecchia e nuova), un `release.json` come quello di GitHub servito
  in locale (`python -m http.server 8765`), poi `FTCSimulator_Windows.exe -- --aggiornamento-da=http://127.0.0.1:8765/release.json`.

## Test

- Logica (stessi numeri del Java):
  `Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/gut_lite/run_tests.gd`
  → 15 test verdi. I test sono scritti per GUT: se installate l'addon GUT, cancellate `tests/gut_lite/`.
- Fisica sulla scena vera: `... --headless --path . -s res://tests/sim_check.gd`
- Urti, catena, HIVE e lancio: `... --headless --path . -s res://tests/sim_check2.gd`
- Partita completa (2:10 in tempo reale): `... --headless --path . -s res://tests/partita_check.gd`
- Gecko laterali: `... --headless --path . -s res://tests/gecko_check.gd`
- Rotazione/slittamento: `... --headless --path . -s res://tests/rotazione_check.gd`
- Mouse e pannelli trascinabili (con finestra): `Godot_v4.6.2-stable_win64.exe --path . -s res://tests/mouse_check.gd`
- Prestazioni (con finestra): `... -s res://tests/fps_check.gd` · foto del README: `... -s res://tests/foto_readme.gd`
- Collisioni delle palline (pavimento, pareti, FLOWER, robot che le schiaccia, tiri veloci):
  `... --headless --path . -s res://tests/collisioni_check.gd`
- Classifica online contro il Firebase vero (scrive voci "TEST" da cancellare, vedi intestazione):
  `... --headless --path . -s res://tests/online_check.gd`
- Tutorial completo con comandi simulati: `... --headless --path . -s res://tests/tutorial_check.gd`
- Parcheggio parziale nel Percorso: `... --headless --path . -s res://tests/percorso_check.gd`
  (rimette a posto da solo la classifica locale)
- Classifiche (un risultato per pilota, prime 10) e partenza nella LOADING ZONE:
  `... --path . -s res://tests/classifica_check.gd -- C:/cartella/foto`
- Robot contro un FLOWER (muso sotto il bordo del fiore, Gecko che tirano fuori le POLLEN):
  `... --headless --path . -s res://tests/fiore_robot_check.gd` (`-- --debug` per il dettaglio)
- Palline sul foam (strada e tempo di arresto, resistenza al rotolamento in field.gd):
  `... --headless --path . -s res://tests/rotolamento_check.gd`
- Aggiornamento automatico (versioni, note della release, finestra nel menu principale; non va in rete):
  `... --path . -s res://tests/aggiornamento_check.gd -- C:/cartella/foto`
- Menu di pausa (sezioni, volumi sui bus audio, cambio dei tasti; rimette a posto le impostazioni):
  `... --path . -s res://tests/menu_check.gd -- C:/cartella/foto`
- Robot che spinge una pallina e si ferma (la pallina deve proseguire), palline incastrate sotto/dentro il robot:
  `... --headless --path . -s res://tests/spinta_check.gd`
- Profilo del muso del robot dal CAD (da dove vengono LABBRO_H e MUSO_H in robot_cad.gd):
  `... --headless --path . -s res://tests/robot_profilo.gd`
- Suono della trazione in un WAV, per ascoltarlo fuori dal gioco:
  `... --headless --path . -s res://tests/audio_trazione.gd -- C:/cartella/trazione.wav`
- Nei test (`res://tests/...`) non partono intro, menu principale e invii alla classifica online.
- ⚠ I test scrivono in `user://` (classifica, record): cancellare `classifica.cfg` dopo averli lanciati.
- Screenshot delle viste: `Godot_v4.6.2-stable_win64.exe --path . -s res://tests/screenshots.gd`

## Rigenerare i modelli 3D (cartella `tools/`)

1. **Campo** (`am-5850 BIOBUZZ.sat`, ACIS): AutoCAD 2025 `accoreconsole` → `ACISIN`, spostamento di +5 m
   (STLOUT vuole l'ottante positivo), `STLOUT` di ogni solido. Nomi e colori dei pezzi letti dal SAT con
   `satnames.py`. Poi `blender -b -P build_field_glb.py -- <stl> field_bodies.json assets/models`.
2. **Robot** (`3200-2627-0003.step`): `python step_to_glb.py <step> robot_raw.glb` (serve
   `pip install cadquery-ocp`), poi `blender -b -P build_robot_glb.py -- robot_raw.glb assets/models`.

## Export

Serve installare i *template di esportazione* di Godot 4.6.2 (Editor → Gestisci template di esportazione).
Poi Progetto → Esporta → «Windows»: esce un unico `FTCSimulator_Windows.exe` (e «macOS» → `FTCSimulator_macOS.zip`).

**Installer per Windows** (`installer/`, Inno Setup 6: `winget install JRSoftware.InnoSetup`): esportato l'exe in
`..\build\v<versione>\`, `powershell -File installer\crea_setup.ps1` crea `FTCSimulator_Setup.exe` nella stessa cartella
(versione presa da `project.godot`). All'inizio chiede *solo per l'utente attuale* (predefinito:
`%LOCALAPPDATA%\Programs\FTC Simulator BIOBUZZ`, senza password di amministratore, si aggiorna da solo) o *per tutti
gli utenti* (Program Files, serve un amministratore; il gioco non puo' scriverci, quindi per aggiornarlo apre la pagina
della release). Menu Start, icona sul desktop, voce in *App installate* con disinstallazione; gli aggiornamenti tengono
la scelta fatta la prima volta. L'`AppId` in `ftcsimulator.iss` non va mai cambiato, altrimenti Windows lo vede come
un programma diverso.

## ⚠ DA VERIFICARE con il team

- **Massa**: pesare il robot (CAD stimato 6,49 kg, parametro 7 kg).
- **VMAX**: cronometrare il robot su 2 m a potenza 0,6 e 1,0.
- **Lanciatore**: il CAD dello StarterBot ha volano + motore; il codice non lo usa. Nel simulatore è montato ma fermo.
- **Ruote Gecko 72 mm agli angoli** (su servo): il codice non comanda i servo, quindi restano ferme.
- **REV Control Hub**: non è nel CAD goBILDA; posizionato come nel video goBILDA (fianco destro della torre).
- Massa delle POLLEN (messa 32 g) e dei NECTAR (55 g).
- Velocità del lanciatore (6,0 m/s) e motore del volano: filmare un tiro vero. L'angolo (71°) viene dal video.
- Il numero di palline per il TIP dipende dalla taratura di ogni HIVE all'evento (circa 8 POLLEN).
- Torretta verticale e cablaggio visti nel video del robot vero: da confrontare con il CAD.
- Le 4 costole blu della HIVE non si sono esportate dal CAD: sono la copia speculare di quelle rosse.
