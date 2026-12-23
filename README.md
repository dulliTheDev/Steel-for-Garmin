# Steel for Garmin

Lokaler Connect-IQ-Prototyp für die Forerunner 265 (416 × 416). Das Beispieltraining umfasst vier Sätze Bankdrücken, drei Sätze Rudern und drei Sätze Kniebeugen. Die Uhr kann bereits Pläne empfangen und Sätze senden. Die iOS-Integration in Iron und die Aufzeichnung als Garmin-Aktivität fehlen noch.

## Bedienung

- UP oder DOWN verändert den grünen Wert. MENU (UP halten) wechselt zwischen Wiederholungen und Gewicht in 2,5-kg-Schritten.
- START speichert den Satz. Während der Pause (im Beispiel 75 oder 90 Sekunden) überspringt START die Restzeit. Bei Ablauf vibriert die Uhr, wenn die App offen ist.
- BACK verlässt die App. Beim nächsten Start lädt Steel die letzte Einheit und berechnet die restliche Pause anhand der gespeicherten Uhrzeit.
- Nach dem letzten Satz zeigt Steel das Gesamtvolumen an. Zweimal START ersetzt die Einheit durch eine neue. BACK bricht die Rückfrage ab. Es gibt noch kein Archiv.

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

Die iPhone-App muss im Connect IQ Mobile SDK die App-ID `0e592613-37af-4f56-9191-07f3b82aa6fb` verwenden. Die Beispiele zeigen Dictionaries, keine JSON-Strings. Ganzzahlen als 32-Bit-Werte übertragen.

### Trainingsplan vom iPhone

```json
{"v":1,"type":"plan","id":"session-42","plan":[["Rudern",3,60000,12,75],["Dips",2,0,8,90]]}
```

Die Uhr akzeptiert den Plan bei offener App vor dem ersten lokalen Satz. Jede Einheit braucht eine eindeutige ID (1 bis 64 Zeichen). Eine Zeile enthält Name (1 bis 16 Zeichen), Satzzahl, Gewicht in Gramm (0 bis 500000 in 500er-Schritten), Wiederholungen (1 bis 99) und Pause in Sekunden (0 bis 600). Maximal sechs Übungen und insgesamt 24 Sätze. Ungültige Pläne und Änderungen einer laufenden Einheit werden ignoriert. IRON auf dem Display zeigt die Übernahme an. Eine separate Empfangsbestätigung für Pläne gibt es noch nicht.

### Satz von der Uhr

```json
{"v":1,"type":"set","id":"session-42","seq":1,"set":{"grams":60000,"reps":12,"completedAt":1780000000},"total":5}
```

Die Nummer seq beginnt bei 1 und läuft über alle Übungen hinweg. completedAt ist die Unix-Zeit in Sekunden. Das iPhone muss jeden Satz genau einmal unter dem Schlüssel (id, seq) speichern und auch bei wiederholtem Empfang bestätigen.

```json
{"v":1,"type":"ack","id":"session-42","seq":1}
```

Erst nach dieser Nachricht sendet die Uhr den nächsten offenen Satz. Bei fehlender Bestätigung wiederholt sie den Versand im Vordergrund nach 30 Sekunden und beim nächsten Öffnen. SYNC ... bedeutet, dass mindestens ein Satz aussteht. Solange das der Fall ist, löst START nach Trainingsende einen neuen Sendeversuch aus und die Einheit kann nicht ersetzt werden. Deshalb importierte Pläne nur mit einem Empfänger testen, der Bestätigungen sendet. Lokale Beispielsätze bleiben auf der Uhr.
