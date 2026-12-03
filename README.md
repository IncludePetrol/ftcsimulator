![FTC Simulator](docs/img/banner.png)

Simulatore di guida gratuito dello **StarterBot goBILDA** sul campo ufficiale **BIOBUZZ** (FIRST Tech Challenge
2026-2027). Comandi e logica di guida sono quelli del codice del robot, la fisica viene dai CAD ufficiali del
campo e del robot, il punteggio segue il Competition Manual.

Creato da **Andrea Parolini**.

![Menu principale](docs/img/titolo.jpg)

## Download

[Ultima versione](https://github.com/IncludePetrol/ftcsimulator/releases/latest) · Guida al download e
all'installazione passo per passo: [includepetrol.github.io/ftcsimulator](https://includepetrol.github.io/ftcsimulator/)

| Sistema | File | Primo avvio |
|---|---|---|
| Windows (consigliato) | `FTCSimulator_Setup.exe` | Installa il simulatore come un programma normale. Con *Installa solo per l'utente attuale* (suggerito) non serve la password di amministratore e si aggiorna da solo; *per tutti gli utenti* lo mette in Programmi, ma poi gli aggiornamenti li installa un amministratore. Lo trovi nel menu Start, sul desktop e in *Impostazioni*, *App*, *App installate*, da dove si disinstalla. Se compare "PC protetto": *Ulteriori informazioni*, poi *Esegui comunque*. |
| Windows (portatile) | `FTCSimulator_Windows.exe` | Senza installazione: doppio clic e parte. Stesso avviso "PC protetto". |
| macOS (Intel e Apple Silicon) | `FTCSimulator_macOS.zip` | Scompattare, poi tasto destro sull'app, *Apri*, *Apri*. In alternativa: *Impostazioni di Sistema*, *Privacy e sicurezza*, *Apri comunque*. |

Su computer con grafica integrata il simulatore parte in grafica Bassa. Se va a scatti: *Opzioni*, *Grafica e pannelli*, *Minima*.

**Aggiornamenti** (dalla 1.2.5): all'avvio il simulatore controlla se su GitHub c'è una versione nuova e la propone nel menu principale con le novità. Su Windows basta *Aggiorna ora*: scarica, controlla il file e si riapre da solo (se è installato, si aggiorna anche la versione in *App installate*); impostazioni, comandi e classifica restano. Su Mac si apre la pagina da cui scaricarla. Si può spegnere da *Opzioni*, *Aggiornamenti*.

## Primo avvio

1. Scrivere il nickname nel menu principale (serve per la classifica).
2. Fare il **Tutorial**: 11 passi, dalla guida al canestro nella HIVE. Ogni passo si completa da solo quando
   l'azione richiesta è fatta.
3. *Gioca*: scegliere alleanza e sfida.

Durante il gioco Esc (o il tasto menu del controller) apre il menu di pausa, a tutto schermo e diviso in sezioni:
sfida e postazione, classifica, audio, grafica e pannelli, comandi, robot e taratura, aggiornamenti.

![Tutorial](docs/img/tutorial.jpg)

## Comandi

Qualsiasi controller: PlayStation, Xbox, Nintendo Switch, 8BitDo, generici, via USB o Bluetooth. I tasti sono
riconosciuti per posizione e le etichette a schermo seguono il controller collegato. Senza controller si usa
la tastiera. Tutti i comandi si possono cambiare, sia sulla tastiera sia sul controller: *Opzioni* (o la pausa),
*Comandi*, clic sul tasto e poi il tasto nuovo. Se il tasto era già usato, i due comandi si scambiano.
Per i controller non standard c'è l'*Assistente controller*, che chiede i comandi uno dopo l'altro.
La tabella qui sotto riporta i tasti predefiniti.

| Azione | PlayStation | Xbox | Nintendo | Tastiera |
|---|---|---|---|---|
| Avanti, indietro, curva | Stick SX | Stick SX | Stick SX | W A S D |
| Rotazione sul posto | Stick DX, o stick SX di lato con Y al centro | come PS | come PS | Frecce, o A D da fermo |
| SLOW 30 % (tenuto) | L2 | LT | ZL | Shift |
| FAST 100 % (tenuto) | R2 | RT | ZR | Spazio |
| Pick up acceso / spento | Croce | A | B | J |
| Espelli (tenuto) | Cerchio | B | A | K |
| Ruote Gecko accese / spente | L1 | LB | L | Q |
| Tira (tenuto, volano acceso) | R1 | RB | R | E |
| Volano acceso / spento | Quadrato | X | Y | F |
| Cambia vista | Triangolo | Y | X | V |
| Ricomincia | Options | Menu | + | R |
| Menu / pausa | Share, PS | View, Guide | -, Home | Esc |
| Pannelli / linea di mira | Croce su / giù | come PS | come PS | H / T |
| Postazione del pilota | Croce sx / dx | come PS | come PS | 1 2 3 |
| Zoom / ricentra | L3 / R3 | LS / RS | Stick premuti | Z / C, rotella del mouse |
| Schermo intero | | | | F11, Alt+Invio, Mac: Ctrl+Cmd+F |

Nei menu: croce o stick per spostarsi, Croce / A per confermare, Cerchio / B per tornare indietro.
La guida è identica nelle tre modalità; cambia solo la velocità massima. I pannelli si spostano col mouse.

![Vista del pilota](docs/img/vista_pilota.jpg)

## Sfide

| Sfida | Obiettivo |
|---|---|
| Guida libera | Campo con POLLEN sparse, senza tempo. |
| Raccolta 2:00 | Più POLLEN possibili in due minuti. |
| Percorso | Partenza dalla LOADING ZONE. Quattro porte di coni in ordine, poi fermarsi con il robot almeno in parte nel riquadro giallo. Ogni cono toccato: +2 s. |
| Partita | Solo TeleOp, 2:00, punteggio BIOBUZZ ufficiale. Il tempo parte al primo movimento. |

### Segnare nella HIVE

La POLLEN passa sotto il volano ed esce dal retro del robot, quasi in verticale. Con il volano acceso, il retro
rivolto al lato aperto della CELL in alto e circa 1 m di distanza, tenere R1. La linea di mira mostra la
traiettoria. Con abbastanza peso (8 POLLEN, oppure 3 NECTAR e 3 POLLEN) la HIVE si ribalta.

![Lancio nella CELL](docs/img/lancio.jpg)

### Punteggio (Competition Manual, tabella 10-2)

| Azione | Punti |
|---|---|
| PARK: robot almeno in parte nella LOADING ZONE a fine partita | 5 |
| HIVE TIP | 20 |
| POLLEN / NECTAR nella CELL in alto a fine partita | 2 ciascuno |
| POLLEN / NECTAR in un FLOWER posseduto | 2 ciascuno |
| Bonus NECTAR più in basso in un FLOWER | 5 |
| POLLEN / NECTAR nel GARDEN | 1 ciascuno |

A ogni TIP entra in campo un NECTAR della propria alleanza; a 60 secondi dalla fine entrano tutti.

![Partita](docs/img/partita.jpg)

## Classifica online

Una sola classifica per tutti i piloti, per Raccolta, Percorso e Partita: le prime 10 di ogni sfida, online e
su questo computer. Nessun account: ogni computer ha un'identità anonima e in classifica compare il nickname.
Per ogni pilota conta solo il risultato migliore, anche se ha giocato da più computer con lo stesso nickname.
Senza connessione (o se la rete blocca il servizio) il risultato resta in coda e viene inviato appena possibile;
nel frattempo vale la classifica locale.

## Musica

Il simulatore riproduce in ordine casuale i brani `.ogg` o `.mp3` presenti in:

- `assets/musica/gioco/` (durante le sfide) e `assets/musica/menu/` (menu principale), inclusi nell'app;
  crediti e licenze in `assets/musica/LEGGIMI.txt`;
- la cartella musica dell'utente, che si apre da *Opzioni*, *Apri cartella musica*.

I volumi sono in *Opzioni*, *Audio*: Generale, Musica, Suoni del campo e Robot (motori, pick up, lanciatore).
Si sentono subito; a zero la musica è spenta.

## Il robot nel simulatore

![StarterBot goBILDA](docs/img/robot.jpg)

- Trazione per lato: motore goBILDA 5203 (19.2:1), ingranaggi 30T:30T sulla ruota posteriore, catena 10T verso
  quella centrale. Le omni anteriori sono libere e 2 mm più alte.
- La rampa di accelerazione protegge la catena: con `ACCEL_TIME` sotto 0,5 s, o senza rampa, la catena si rompe
  e il robot tira da un lato.
- Urti, slittamento delle gomme sul foam e rotazioni dopo un contatto fuori asse sono simulati.
- L'intake prende solo POLLEN (fino a 4); i NECTAR si possono solo spingere.
- I parametri da tarare con il robot vero (`VMAX`, `MASSA`, `DERIVA_RUOTE`, `LANCIO_VELOCITA`, `LANCIO_ANGOLO`)
  sono in *Opzioni*, *Robot e taratura*; *Rimetti i valori del codice* li ripristina.

## Per chi sviluppa

Godot 4.6: *Importa*, `project.godot`, F5. Documentazione tecnica completa in [LEGGIMI.md](LEGGIMI.md).

| Percorso | Contenuto |
|---|---|
| `scripts/drive_logic.gd` | Replica di `GuidaRobot.java`, coperta da test. |
| `scripts/robot.gd`, `scripts/robot_cad.gd` | Fisica del robot, modello, intake, lanciatore. |
| `scripts/field.gd`, `scripts/hive.gd` | Campo, collisioni, HIVE. |
| `scripts/sfide.gd`, `scripts/punteggio.gd` | Sfide e punteggio. |
| `scripts/classifica.gd`, `scripts/classifica_online.gd` | Classifica locale e online (Firebase). |
| `scripts/tutorial.gd`, `scripts/ui/` | Tutorial, menu, interfaccia, stile, logo. |
| `scripts/audio_robot.gd`, `scripts/audio_campo.gd`, `scripts/musica.gd` | Suoni sintetizzati e colonna sonora. |
| `firebase/` | Regole di sicurezza del database della classifica. |
| `sito/` | Sito su GitHub Pages: a ogni push su `main` il workflow `.github/workflows/sito.yml` lo copia nel ramo `gh-pages`. |
| `tools/` | Conversione dei CAD (STEP, SAT) in modelli 3D. |
| `tests/` | Test automatici: logica, fisica, collisioni, tutorial, classifica online, interfaccia. |

Test della logica di guida: `godot --headless --path . -s res://tests/gut_lite/run_tests.gd`

## Crediti e licenze

- Progetto e sviluppo: Andrea Parolini.
- Campo BIOBUZZ: modello CAD AndyMark am-5850, FIRST Tech Challenge.
- Robot: goBILDA FTC StarterBot 2026-2027, CAD 3200-2627-0003.
- Regole e punteggio: BIOBUZZ Competition Manual e Event Field Setup Guide 2026-2027, FIRST.
- Font: Chakra Petch, SIL Open Font License 1.1 (`assets/font/OFL.txt`).
- Musica di gioco: "Retroracing Nightlife / Into the night", mix di glitchart da "Into the Night" di cosmac
  (CC-BY 3.0) e "Retroracing Nightlife" di Bogart VGM (CC-BY 4.0), licenza
  [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/),
  [OpenGameArt](https://opengameart.org/content/retroracing-nightlife-into-the-night-cosmac-bogart-vgm).
- Musica del menu: "06-06-19 Synthwave" di Spring, licenza
  [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/),
  [OpenGameArt](https://opengameart.org/content/06-06-19-synthwave).
- Motore: Godot Engine 4.6, fisica Jolt.

FIRST, FIRST Tech Challenge e BIOBUZZ sono marchi di FIRST. goBILDA e AndyMark sono marchi dei rispettivi
proprietari. Progetto non ufficiale e gratuito.
