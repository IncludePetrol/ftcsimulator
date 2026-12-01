# 🐝 FTC Simulator · BIOBUZZ 2026-2027

**Un simulatore di guida gratuito per le squadre FIRST® Tech Challenge.**
Allenati a pilotare lo **StarterBot goBILDA** sul campo ufficiale **BIOBUZZ** prima di toccare il robot vero:
stessi comandi, stessa logica di guida del codice del robot, fisica realistica, punteggio di gara e classifica online.

Creato da **Andrea Parolini**.

![Il campo BIOBUZZ nel simulatore](docs/img/copertina.jpg)

---

## ✨ Cosa c'è dentro

| | |
|---|---|
| 🏟️ **Campo vero** | Ricavato dal modello 3D ufficiale AndyMark del campo BIOBUZZ: piastrelle, perimetro, HIVE, 4 FLOWER, nastri, POLLEN e NECTAR al posto giusto. |
| 🤖 **Robot vero** | Lo StarterBot goBILDA dal suo CAD: ruote Hogback e omni, catena, intake con Gecko e rulli, lanciatore a volano. Massa e baricentro calcolati dal CAD. |
| 🎮 **Guida identica al robot** | La logica è quella di `GuidaRobot.java`: modalità SLOW / NORMALE / FAST, deadzone, rampa di accelerazione, curva. |
| ⚙️ **Fisica realistica** | Motori goBILDA 5203, gomme che slittano sul foam, urti che fanno girare il robot, catena che si rompe se acceleri troppo di colpo. |
| 🍯 **HIVE che si ribaltano** | Celle in policarbonato trasparente: con ~8 POLLEN (o 3 NECTAR + 3 POLLEN) la HIVE si ribalta, proprio come sul campo vero. |
| 🏆 **Classifica online** | Punteggio BIOBUZZ ufficiale e una classifica unica per tutti i piloti, da scuola e da casa (con il nickname, niente account). |
| 🎓 **Tutorial** | 11 passi guidati: guida, curve, rotazione, SLOW/FAST, raccolta, Gecko, lancio e canestro nella HIVE. |
| 🔊 **Suoni veri** | Fischio del riduttore planetario dei motori, catena, ruote sul foam, colpi delle palline su pavimento, pareti e FLOWER, sirene della partita. |

---

## 🚀 Come si avvia

👉 **[Scarica l'ultima versione dalla pagina Releases](https://github.com/IncludePetrol/ftcsimulator/releases/latest)**

### Windows
1. Scarica **`FTCSimulator_Windows.exe`**.
2. Doppio clic. Se Windows mostra "PC protetto": *Ulteriori informazioni → Esegui comunque*.

### Mac (Intel e Apple M1/M2/M3)
1. Scarica **`FTCSimulator_macOS.zip`** e scompattalo: esce **FTC Simulator BIOBUZZ.app**.
2. La prima volta: **tasto destro sull'app → Apri → Apri** (l'app non è firmata da Apple).
   Se non basta: *Impostazioni di Sistema → Privacy e sicurezza → Apri comunque*.

> 💡 Su computer lenti o Mac con grafica integrata (es. MacBook Air M1) il simulatore parte da solo
> in grafica **Bassa**. Se va a scatti, nel menu scegli **Grafica: Minima**.

### Controller
Va bene **qualsiasi controller**: PlayStation (PS4/PS5), Xbox, Nintendo Switch (Pro Controller e Joy-Con
in coppia), 8BitDo, Logitech, generici. Collegalo via USB o Bluetooth e premi un tasto.
I tasti si riconoscono **per posizione** e a schermo compaiono le etichette del tuo controller.
Se un controller strano non risponde bene: *Menu → Controller → Rimappa i tasti*.
Senza controller si gioca anche con la tastiera.

### Primo avvio
Si apre il **menu principale**: scrivi il tuo **nickname**, poi scegli **Tutorial** (consigliato la prima volta)
oppure **Gioca** e la sfida. Durante il gioco **Esc** (o il tasto menu del controller) apre il menu di pausa,
da cui si torna al menu principale.

![Menu principale](docs/img/titolo.jpg)

---

## 🎮 Comandi

![Vista dal posto del pilota](docs/img/vista_pilota.jpg)

### Perché questa mappa
- **Le dita restano sugli stick**: la guida usa i due stick e i grilletti, come nel codice del robot.
- **Indici sui dorsali per le azioni che servono mentre guidi**: **L1** accende e spegne le ruote **Gecko**
  laterali (servono quando una pallina arriva di lato), **R1** tira finché lo tieni.
- **Guida uguale in SLOW, NORMALE e FAST**: lo stick SX va avanti/indietro e curva; se lo tieni al centro in
  verticale e lo sposti di lato il robot ruota sul posto. Lo stick DX ruota sempre sul posto.
- **Tasti frontali per gli interruttori**: pick up e volano si accendono/spengono con un tasto solo; espelli è
  "tenuto" perché serve per poco.
- **Croce direzionale e stick premuti** per le cose del simulatore (pannelli, viste, postazione).

| Comando | PlayStation | Xbox | Nintendo | Tastiera |
|---|---|---|---|---|
| Avanti / indietro + curva | Stick SX | Stick SX | Stick SX | W A S D |
| Rotazione sul posto | Stick DX ↔, oppure stick SX ↔ con Y al centro | Stick DX ↔ / SX ↔ | Stick DX ↔ / SX ↔ | ← →, oppure A D da fermo |
| **SLOW** (tenuto, 30%) | L2 | LT | ZL | Shift |
| **FAST** (tenuto, 100%) | R2 | RT | ZR | Spazio |
| Pick up acceso / spento | ✕ | A | B | J |
| Espelli (tenuto) | ◯ | B | A | K |
| Ruote **Gecko** laterali (accese / spente) | L1 | LB | L | Q |
| **Tira** (tenuto, volano acceso) | R1 | RB | R | E |
| Volano acceso / spento | □ | X | Y | F |
| Cambia vista | △ | Y | X | V |
| Ricomincia | Options | Menu | + | R |
| Menu / pausa | Share, PS, touchpad | View, Guide | −, Home | Esc |
| Mostra / nascondi pannelli | croce ↑ | croce ↑ | croce ↑ | H (F1–F5 singoli) |
| Linea di mira | croce ↓ | croce ↓ | croce ↓ | T |
| Postazione del pilota | croce ← → | croce ← → | croce ← → | 1 2 3 |
| Zoom / ricentra vista | L3 / R3 | LS / RS | stick premuti | Z / C |
| Schermo intero | – | – | – | F11, Alt+Invio, Mac: Ctrl+Cmd+F |

I **pannelli** (Driver Hub, controller, HUD, punteggio) si **spostano trascinandoli col mouse**.

---

## 🏁 Sfide

| Sfida | Cosa fare |
|---|---|
| **Guida libera** | Gira per il campo e raccogli le POLLEN, senza tempo. |
| **Raccolta 2:00** | Raccogli più POLLEN che puoi in 2 minuti. |
| **Percorso** | Passa le 4 porte di coni in ordine e parcheggia nel riquadro giallo. Ogni cono toccato: +2 s. |
| **Partita** | Come in gara, solo TeleOp: 2:00 con il punteggio BIOBUZZ vero. |

![Percorso visto dall'alto](docs/img/vista_alto_percorso.jpg)

### Come si segna nella HIVE
La POLLEN raccolta passa sotto il volano ed **esce dal retro del robot**, quasi verticale (come nel video goBILDA).
Accendi il volano, metti **il retro del robot verso il lato aperto della CELL in alto**, a circa **1 metro**, e tieni **R1**.
La linea di mira (croce ↓ / T) mostra dove andrà la pallina.

![Lancio nella CELL](docs/img/lancio.jpg)

Le celle sono **trasparenti**: vedi sempre quante palline ci sono. Con abbastanza peso la HIVE **si ribalta** (+20 punti)
e le palline cadono.

![HIVE trasparente con le POLLEN](docs/img/hive_trasparente.jpg)

### Punteggio BIOBUZZ (Competition Manual, tabella 10-2)

| Azione | Punti |
|---|---|
| PARK (robot almeno in parte nella LOADING ZONE a fine partita) | 5 |
| HIVE TIP | 20 |
| POLLEN/NECTAR rimasti nella CELL in alto a fine partita | 2 ciascuno |
| POLLEN/NECTAR in un FLOWER posseduto | 2 ciascuno |
| Bonus NECTAR più in basso in un FLOWER | 5 |
| POLLEN/NECTAR nel GARDEN | 1 ciascuno |

A ogni TIP entra in campo uno dei NECTAR della tua alleanza; a 60 secondi dalla fine entrano tutti.

![Partita con il punteggio](docs/img/partita.jpg)

### 🏆 Classifica online
Scrivi il tuo **nickname** nel menu principale e gioca: il tuo miglior risultato di Raccolta, Percorso e Partita
va nella **classifica online**, unica per tutti (da scuola e da casa). Non serve nessun account: ogni computer ha
un'identità anonima e conta solo il nickname. Se manca internet (o la rete della scuola blocca il servizio)
il risultato viene inviato appena la connessione torna; nel frattempo vale la classifica di quel computer.

![Menu con classifica e opzioni](docs/img/menu.jpg)

---

## 🎓 Tutorial

![Tutorial](docs/img/tutorial.jpg)

Undici passi guidati: si va avanti da soli quando hai fatto la cosa richiesta (**Options / Menu / + / R** salta il passo).

---

## 🔧 Il robot (e cosa ci insegna)

![Lo StarterBot goBILDA](docs/img/robot.jpg)

- **Trazione**: per lato, motore goBILDA 5203 (19.2:1, 312 RPM) → ingranaggi 30T:30T → ruota posteriore →
  catena 10T-10T → ruota centrale. Le **omni** davanti girano libere e sono 2 mm più alte (drop-center).
- **La rampa serve!** Se nel menu abbassi `ACCEL_TIME` sotto 0,5 s, o togli la rampa, la **catena in plastica si rompe**:
  la ruota centrale va in folle e il robot tira da una parte. Con la rampa del codice (2 s) non succede mai.
- **Urti veri**: se prendi un ostacolo con un angolo il robot ruota; le gomme slittano sul foam.
- **Intake**: rulli e Gecko tirano dentro solo le POLLEN (i NECTAR si possono solo spingere), fino a 4 nel robot.

### Parametri da tarare col robot vero (Menu → Parametri)
`VMAX` (cronometro su 2 m), `MASSA` (pesatelo!), `DERIVA_RUOTE` (quanto gira facilmente),
`LANCIO_VELOCITA` / `LANCIO_ANGOLO` (filmate un tiro). Il pulsante **"Valori del codice"** rimette tutto a posto.

---

## 🗂️ Struttura del progetto (per chi programma)

| Cartella / file | Contenuto |
|---|---|
| `scripts/drive_logic.gd` | Replica esatta di `GuidaRobot.java` (coperta da test). |
| `scripts/robot.gd` | Fisica del robot: ruote a raycast, motori DC, gomme, catena. |
| `scripts/robot_cad.gd` | Modello 3D, intake, Gecko, lanciatore, linea di mira. |
| `scripts/field.gd`, `scripts/hive.gd` | Campo, collisioni, HIVE che si ribaltano. |
| `scripts/sfide.gd`, `scripts/punteggio.gd` | Sfide e punteggio BIOBUZZ. |
| `scripts/classifica.gd`, `scripts/classifica_online.gd` | Classifica locale e online (Firebase, piano gratuito). |
| `scripts/tutorial.gd`, `scripts/ui/schermata_iniziale.gd`, `scripts/ui/intro.gd` | Tutorial, menu principale, animazione di avvio. |
| `scripts/audio_robot.gd`, `scripts/audio_campo.gd` | Suoni sintetizzati: motori, catena, palline, campo. |
| `firebase/` | Regole di sicurezza del database della classifica. |
| `scripts/input_reader.gd` | Controller universale e rimappatura. |
| `scripts/ui/` | Interfaccia (Driver Hub, HUD, menu). |
| `tools/` | Pipeline che converte i CAD (STEP/SAT) nei modelli 3D. |
| `tests/` | Test automatici (logica, fisica, collisioni delle palline, HIVE, lancio, classifica online, mouse, prestazioni). |
| `LEGGIMI.md` | Documentazione tecnica dettagliata. |

Per aprirlo: **Godot 4.6** → *Importa* → `project.godot` → F5.
Test della logica: `godot --headless --path . -s res://tests/gut_lite/run_tests.gd`.

---

## 🙏 Crediti
- Ideato, progettato e programmato da **Andrea Parolini**.
- Campo **BIOBUZZ™**: modello CAD ufficiale **AndyMark** am-5850 / *FIRST® Tech Challenge*.
- Robot: **goBILDA® FTC StarterBot 2026-2027** (CAD 3200-2627-0003).
- Regole e punteggio: *BIOBUZZ Competition Manual* (TU01) e *Event Field Setup Guide 2026-2027* di **FIRST®**.
- Realizzato con **Godot Engine 4.6** (fisica Jolt).

*FIRST®, FIRST® Tech Challenge e BIOBUZZ™ sono marchi di FIRST®. goBILDA® e AndyMark sono marchi dei rispettivi proprietari.
Progetto non ufficiale e gratuito.*
