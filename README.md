# Sommerhaus-Liga & TippTation

Fantasy-Liga für zwei Personen zur 11. Staffel von „Das Sommerhaus der Stars“ (RTL, 2026).

**Spielen:** https://moritzbauer171-art.github.io/Sommerhaus/

**Android-App:** [Sommerhaus-Liga.apk herunterladen](https://github.com/moritzbauer171-art/Sommerhaus/releases/latest/download/Sommerhaus-Liga.apk)

- Geführter Ablauf: Einrichtung, Draft, Saisontipps, und pro Folge Wochentipps, Punkte während der Folge, Auszüge und Abschluss.
- Die Punkte werden in Supabase gespeichert. Jede Liga hat einen eigenen Link (`…#liga=CODE`). Wer den Link hat, sieht und bearbeitet dieselbe Liga.
- Auf Android bietet Chrome „App installieren“ an, auf dem iPhone geht es über Teilen → „Zum Home-Bildschirm“.

## Aufbau

- `index.html`: die komplette Liga als eine Datei (GitHub Pages)
- `manifest.webmanifest`, `icons/`: App-Name und Icons für die Installation
- `app/`: Android-Hülle (Capacitor), die die Live-Seite lädt
- `.github/workflows/android.yml`: baut die APK automatisch, sobald sich etwas in `app/` ändert, und stellt sie unter „Releases“ bereit

## GitHub Pages einschalten

Settings → Pages → „Deploy from a branch“ → Branch `main`, Ordner `/ (root)` → Save.

## TippTation: Wettspiel zu Temptation Island VIP, Staffel 7

**Spielen:** https://moritzbauer171-art.github.io/Sommerhaus/temptation/

- Reines Wettspiel für 2 bis 6 Leute, jede*r auf dem eigenen Handy. Wer die Liga erstellt, ist Admin. Alle starten mit 100 Temptationdollar (T$); Einsätze gehen vom Konto ab, Gewinne kommen drauf. Wer nach dem Finale am meisten hat, gewinnt.
- Jede*r bekommt beim Beitreten einen persönlichen Anmeldecode (z. B. `ABCD-EFGH`). Der Server prüft ihn bei jedem Zugriff; nur der Admin darf die Liga ändern und kann verlorene Codes neu ausstellen.
- Oberfläche wie eine Wett-App: Antworten als Kacheln mit „Einsatz → möglicher Gewinn“, Wettschein-Leiste unten, Kontostand im Kopf. Den genauen Betrag gibt es erst, wenn mindestens drei Leute auf eine Frage gesetzt haben, damit niemand einzelne Einsätze zurückrechnen kann. Vorher steht dort „bis …“.
- Wettbüro mit Pott-Prinzip: Alle Einsätze einer Frage landen in einem Pott, die Richtigen teilen ihn sich im Verhältnis ihrer Einsätze, in ganzen T$ mit exakter Restverteilung (größter Rest zuerst). Pötte ohne Gewinner wandern als Jackpot in den Grenz-Pott der nächsten Folge.
  - Wettschein pro Folge (höchstens 25 T$, im Finale 50 T$), nur zu den Vergebenen: „Wie weit geht es heute?“ (Nur Flirten / Kuscheln / Kuss / Gemeinsame Nacht, hier liegt der Jackpot) und „Bei welchem Paar fließen Tränen?“ (Paare oder „Bei keinem“), dazu eigene Fragen des Admins. An jeder Antwort steht, was der Einsatz gerade bringen würde.
  - Treue-Tipp: kostenlos eine*n Vergebene*n wählen, die oder der nicht weiter als Flirten geht (+5 T$), nicht zweimal hintereinander dieselbe Person. Wer pleite ist, kann damit wieder Geld holen.
  - Blitzwetten: Während der Folge kann jede*r bis zu 3 rausschicken, der Admin beliebig viele. Mit Countdown (30 s bis 5 Min, bis 10 T$). Der Server nimmt nach Ablauf nichts mehr an (Serverzeit, 3 s Kulanz). Liegt niemand richtig, gibt es den Einsatz zurück. Technik: Mitspieler*innen legen ihren Vorschlag in einen leeren Live-Platz der Folge (`box`), das Handy des Admins macht daraus die Blitzwette. Dafür muss die App beim Admin offen sein.
  - Wett-Tafel: Ab Folgenstart sehen alle, wer worauf gesetzt hat. Die Auflösung läuft danach als Show auf jedem Handy; bis dahin ändert sich kein Kontostand. Dazu gibt es pro Folge Titel wie „Hellseher*in“ oder „Pechvogel“.
  - Langzeitwetten (bis 30 T$, vor dem Saisonstart): je Paar gemeinsam oder getrennt, ob ein Paar vorzeitig abbricht und bei welchem Paar zuerst die Grenze fällt. Abreisen gibt es nur hier, weil sie in der Sendung selten sind.
- Wetten-Baukasten im Adminmodus: Frage + Antwort-Baustein (Paare, Vergebene, Ja/Nein oder eigene Antworten) + Schalter (mit „Bei keinem/Niemand“, pro Paar einzeln, mehrere richtig, Jackpot) + Zeitpunkt (jede Folge oder Langzeitwette), mit Vorschau. Folgen-Wetten werden beim Öffnen einer Folge eingefroren, Langzeitwetten beim Saisonstart.
- Textmodus für den Admin: auf jeden Text tippen und ändern; die Änderung gilt für alle. Zahlen im Text bleiben als {n} dynamisch.
- Nach jeder Folge fragt die App den Admin Schritt für Schritt nur die Wetten ab, auf die jemand gesetzt hat, und verteilt dann die Pötte.
- Rad der Versuchung: Vor jeder Folge dreht der Admin das Rad, das sich auf allen Handys gleichzeitig dreht und eins von drei Minispielen wählt (nie zweimal dasselbe hintereinander). Kokosnuss: drei Runden an der Palme (einfach, doppelt, dreifach). Finger auf dem Bildschirm heißt festhalten, loslassen heißt abspringen, der Affe blufft mit Würfen und Bananen; der Pott wird nach Punkten geteilt. Strandlauf: 120 Schritte über Strand, Flachwasser und Steg, unten abwechselnd links und rechts tippen, an acht Hindernissen das Feld „Springen“ darüber drücken (oder den Daumen dorthin hochziehen), spät abgesprungen gibt es einen Turbo. Laufen und Springen sind bewusst getrennte Felder: Beim schnellen Tippen liegen echte Daumen oft gleichzeitig auf, „beide zusammen“ taugt deshalb nicht als Signal. Ringwurf: 40 Sekunden lang Ringe auf Flaschen wischen (10, 25, 50 auf der Krabbe, 100 Gold, 150 Möwe), Treffer in Folge zählen bis zum Vierfachen, die letzten zehn Sekunden doppelt. Einsatz 5 T$, freiwillig, ab zwei Leuten. Bei Strandlauf und Ringwurf bekommt Platz 1 zwei Drittel, Platz 2 ein Drittel. Was niemand gewinnt, geht in den Jackpot der Folge.
- Technik der Minispiele: Gezeichnet wird auf einem Canvas (390 Einheiten breit), Figuren tragen das Profilfoto als Kopf, alle Klänge entstehen im Browser. Jedes Spiel belegt eine Pseudo-Folge 41 bis 98 (`live:G:1` = Einsatz, `live:G:2` = Ergebnis, `live:G:3` und höher = leere Lebenszeichen). Das Handy des Admins öffnet und schließt die Plätze, gerechnet wird mit der Serverzeit. Alles, was nach Zufall aussieht, steckt im `seed` und ist auf jedem Handy gleich. Ergebnisse aus älteren Fassungen der Spiele werden weiter nach ihren alten Regeln abgerechnet.
- Live-Leitung: Solange ein Spiel offen ist, sprechen die Handys direkt miteinander über Supabase Realtime (öffentlicher Broadcast-Kanal `tipptation-CODE-G`, WebSocket mit Protokoll 1.0.0). Darüber laufen nur Positionen, Zwischenstände, Reaktionen und Tomaten, nie Geld. Klappt die Verbindung nicht, etwa weil in den Realtime-Einstellungen „Allow public access“ aus ist, laufen die Spiele trotzdem: Die anderen werden dann über die Lebenszeichen in der Datenbank verfolgt, und die Reaktionen fehlen.
- Anmeldung: Neue Leute lässt der Server nur herein, solange `phase` auf `join` steht. Öffnet der Admin die Anmeldung während der Saison noch einmal („Link & Mitspieler*innen“, „Anmeldung öffnen“), schickt sein Handy `phase: "join"` und die echte Phase in `ph`, dazu den Zeitpunkt in `late`. Nach einem Tag oder bei sechs Leuten schließt sie von selbst. Nachzügler stehen nicht in `order` und werden hinten angehängt; Langzeitwetten bleiben für sie zu.
- Profilfotos: jede*r wählt eins aus und schneidet es im Kreis zu. Das Handy verkleinert es auf höchstens 112 × 112 Pixel (rund 4 KB) und legt es in das offene Foto-Fach (`live:99:N`, Pseudo-Folge 99 in den Ligadaten). Solange das Fach offen ist, hält der Server den Inhalt verdeckt; das Handy des Admins schließt es und öffnet das nächste. Bis dahin wartet das Foto auf dem eigenen Gerät. Zu große Fotos schickt die App automatisch kleiner. Höchstens 99 Fächer pro Liga.
- Demomodus: mit drei Bots (Paula, Kenan, Lotte), wahlweise von vorn oder mitten in der Staffel. Läuft komplett auf dem Handy ohne Server, die echte Liga bleibt unberührt.
- Der Admin öffnet jede Folge, schließt die Wetten, trägt nach der Folge die Antworten ein und startet die Show. Startguthaben, Höchsteinsätze und Treue-Bonus lassen sich im Adminmodus ändern, ebenso ein vorzeitig abgereistes Paar.
- Name ändern: Jede*r ändert den eigenen Namen im Profil, jederzeit (`tl_rename`, höchstens 16 Zeichen, kein Name doppelt in einer Liga). Anmeldecode, Wetten und Konto hängen an der Person, nicht am Namen.
- HUD fürs iPad: dieselbe Seite mit `#hud=CODE` statt `#liga=CODE` (Demo: `#hud=demo`). Ein zweiter Bildschirm neben dem Fernseher, der nur zuschaut: Neue Blitzwetten füllen den Bildschirm mit Countdown und Ton, danach kommen Einsätze und Gewinner. Dazu Kontostand, Wett-Tafel im Wechsel, die Minispiele mit Zwischenstand und die Auflösung als gemeinsame Show. Bis die Show gelaufen ist, zeigt das HUD den alten Kontostand. Es braucht keinen Platz in der Liga und keinen Anmeldecode: `tl_watch` liefert mit dem Ligacode allein dasselbe wie einer fremden Person, offene Wetten bleiben also verdeckt. Den QR-Code dafür erzeugt die App selbst (Menüpunkt „HUD fürs iPad“).
- Datenbank: seit dem 25. Dezember 2026 das eigene Supabase-Projekt `TippTation` (`jbejskqqmrdohwrmjocp`). `temptation/schema.sql` legt Tabellen und Funktionen komplett neu an. Die Tabellen liegen im Schema `tt`, das die Schnittstelle nicht ausliefert; Handys erreichen nur die `tl_*`-Funktionen. Der öffentliche Schlüssel (`sb_publishable_…`) steht in der App und gehört nur in die Kopfzeile `apikey`. Ligen aus der alten Datenbank wurden nicht übernommen. Im kostenlosen Tarif pausiert Supabase ein Projekt nach etwa einer Woche mit wenig Zugriffen; wecken lässt es sich im Supabase-Dashboard mit „Resume project“. Die Sommerhaus-Liga nutzt weiter das alte Projekt.
- Gespeichert in Supabase: die Liga als ein Dokument, Wetten pro Person (`league_entries`), Codes nur als Hash (`league_players`). Zugriff ausschließlich über die `tl_*`-Funktionen. Der Server prüft Kontostand und Höchsteinsätze (Startguthaben plus die vom Admin-Gerät eingetragenen Auszahlungen minus alle Einsätze) und liefert fremde Einsätze erst nach Wettschluss aus (Langzeitwetten erst nach dem Finale); vorher gibt es nur die Pott-Summen.
