# Steel for Garmin

Lokaler Connect-IQ-Prototyp für die Forerunner 265 (416 × 416). Die vier Sätze Bankdrücken dienen als Beispieldaten. Die App verbindet sich noch nicht mit Iron und erstellt keine Garmin-Aktivität.

## Bedienung

- UP oder DOWN verändert den grünen Wert. MENU (UP halten) wechselt zwischen Wiederholungen und Gewicht in 2,5-kg-Schritten.
- START speichert den Satz. Während der 90 Sekunden Pause überspringt START die Restzeit. Bei Ablauf vibriert die Uhr, wenn die App offen ist.
- BACK verlässt die App. Beim nächsten Start lädt Steel die letzte Einheit und berechnet die restliche Pause anhand der gespeicherten Uhrzeit.
- Nach vier Sätzen zeigt Steel das Gesamtvolumen an. Zweimal START ersetzt die Einheit durch eine neue. BACK bricht die Rückfrage ab. Es gibt noch kein Archiv.

## Entwicklung

Im Garmin Connect IQ SDK Manager das SDK und das Geräteprofil fr265 installieren. Den bin-Ordner des SDK in PATH aufnehmen und CIQ_KEY auf den Pfad zum eigenen DER-Entwicklerschlüssel setzen. Den Schlüssel außerhalb des Projekts aufbewahren.

```sh
mkdir -p bin
monkeyc -f monkey.jungle -d fr265 -y "$CIQ_KEY" -o bin/Steel.prg
connectiq
monkeydo bin/Steel.prg fr265
```

Die Tests prüfen den Wiedereinstieg während einer Pause sowie Abschluss und Volumen. Bei laufendem Simulator ausführen.

```sh
monkeyc -f monkey.jungle -d fr265 -y "$CIQ_KEY" -t -o bin/Tests.prg
monkeydo bin/Tests.prg fr265 -t
```

## Geplante Iron-Anbindung

Für den Abgleich über das Connect IQ Mobile SDK benötigt jeder Satz eine stabile ID aus Iron. Mengen sind in Gramm und Zeitpunkte in Unix-Sekunden gespeichert. Vor dem Versand abgeschlossene Sätze lokal puffern und erst nach Bestätigung durch Iron aus der Warteschlange nehmen. Doppelte Übertragungen anhand der ID erkennen.
