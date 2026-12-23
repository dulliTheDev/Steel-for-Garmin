# Steel for Garmin 0.3

Connect-IQ-App für die Forerunner 265. Steel zeichnet eine FIT-Aktivität mit SPORT_TRAINING und SUB_SPORT_STRENGTH_TRAINING auf. Die App hat eigene Datenseiten. Die Garmin-Standardseiten und die automatische Wiederholungserkennung werden nicht übernommen. Steel markiert Satzenden als Runden. Gewichte und Wiederholungen werden nicht als native Garmin-Satztabelle exportiert. Die iOS-Integration steht noch aus.

## Bedienung

- START beginnt die Aufzeichnung. Ein neuer freier Durchgang umfasst bis zu 100 Sätze. Du kannst jederzeit aufhören. Eine offene Einheit aus der vorherigen Version kann noch den Beispielplan enthalten.
- BACK/LAP beendet einen Satz und startet die Satzpause (frei 90 Sekunden). Erneutes Drücken überspringt die Pause. Die Aktivitätszeit läuft während der Satzpause weiter.
- UP und DOWN wechseln zwischen der Satzansicht und drei Datenseiten.
- Halte UP auf einer Datenseite gedrückt. UP/DOWN wechselt die grün markierte Kennzahl, START geht zum nächsten Feld, BACK beendet die Bearbeitung. Jede Änderung wird sofort lokal gespeichert. In der Satzansicht bearbeitest du auf dieselbe Weise Gewicht und Wiederholungen außerhalb der Satzpause.
- START während der Aufzeichnung stoppt die Zeit. Mit UP/DOWN Fortsetzen, Speichern oder Verwerfen auswählen und mit START bestätigen. Verwerfen benötigt eine zweite Bestätigung. BACK setzt das Training fort. Bereits an Iron übermittelte Sätze bleiben dort erhalten.
- Nach dem Speichern die Uhr mit Garmin Connect synchronisieren. Die lokale Satzliste dient der laufenden Einheit und ist kein Archiv.

## Datenseiten

| Seite | Oben | Mitte | Unten |
|---|---|---|---|
| 1 | Trainingszeit | Puls | Kalorien |
| 2 | Durchschnittspuls | Maximalpuls | Uhrzeit |
| 3 | Sätze | Volumen in kg | Pausentimer |

Alle neun Felder sind frei belegbar. Gewicht und Wiederholungen stehen ebenfalls zur Auswahl. Fehlende Messwerte erscheinen als zwei Striche.

## Entwicklung

Im Garmin Connect IQ SDK Manager das SDK und das Geräteprofil fr265 installieren. Den bin-Ordner des SDK in PATH aufnehmen und CIQ_KEY auf den Pfad zum eigenen DER-Entwicklerschlüssel setzen. Den Schlüssel außerhalb des Projekts aufbewahren.

```sh
mkdir -p bin
monkeyc -f monkey.jungle -d fr265 -y "$CIQ_KEY" -o bin/Steel.prg
connectiq
monkeydo bin/Steel.prg fr265
```

Die Tests prüfen den Wiedereinstieg während einer Pause sowie Abschluss, Volumen, Nachrichten und Planvalidierung. Bei laufendem Simulator ausführen.

```sh
monkeyc -f monkey.jungle -d fr265 -y "$CIQ_KEY" -t -o bin/Tests.prg
monkeydo bin/Tests.prg fr265 -t
```

## Nachrichten für Iron, Version 1

Für die Beta gilt die separate App-ID `c2d63300-5355-49b3-a254-3f099eb522cc`. Für die reguläre Version gilt Folgendes. Die iPhone-App muss im Connect IQ Mobile SDK die App-ID `0e592613-37af-4f56-9191-07f3b82aa6fb` verwenden. Die Beispiele zeigen Dictionaries, keine JSON-Strings. Ganzzahlen als 32-Bit-Werte übertragen.

### Trainingsplan vom iPhone

```json
{"v":1,"type":"plan","id":"session-42","plan":[["Rudern",3,60000,12,75],["Dips",2,0,8,90]]}
```

Die Uhr akzeptiert den Plan bei offener App vor dem ersten lokalen Satz. Jede Einheit braucht eine eindeutige ID (1 bis 64 Zeichen). Eine Zeile enthält Name (1 bis 16 Zeichen), Satzzahl, Gewicht in Gramm (0 bis 500000 in 500er-Schritten), Wiederholungen (1 bis 99) und Pause in Sekunden (0 bis 600). Maximal sechs Übungen und insgesamt 24 Sätze. Ungültige Pläne und Änderungen einer laufenden Einheit werden ignoriert. Der Übungsname erscheint auf der Satzseite. Eine separate Empfangsbestätigung für Pläne gibt es noch nicht.

### Satz von der Uhr

```json
{"v":1,"type":"set","id":"session-42","seq":1,"set":{"grams":60000,"reps":12,"completedAt":1780000000},"total":5}
```

Die Nummer seq beginnt bei 1 und läuft über alle Übungen hinweg. completedAt ist die Unix-Zeit in Sekunden. Das iPhone muss jeden Satz genau einmal unter dem Schlüssel (id, seq) speichern und auch bei wiederholtem Empfang bestätigen.

```json
{"v":1,"type":"ack","id":"session-42","seq":1}
```

Erst nach dieser Nachricht sendet die Uhr den nächsten offenen Satz. Bei fehlender Bestätigung wiederholt sie den Versand im Vordergrund nach 30 Sekunden und beim nächsten Öffnen. Nach Trainingsende zeigt „Sync offen“ ausstehende Bestätigungen an. Solange das der Fall ist, löst START nach Trainingsende einen neuen Sendeversuch aus und die Einheit kann nicht ersetzt werden. Deshalb importierte Pläne nur mit einem Empfänger testen, der Bestätigungen sendet. Lokale Beispielsätze bleiben auf der Uhr.
