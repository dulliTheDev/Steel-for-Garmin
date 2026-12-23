# Steel Field 0.1.0-beta.1

Separates experimentelles Connect-IQ-Datenfeld für die Forerunner 265 ab Connect IQ API 5.0. Das Hauptprojekt bleibt eine eigenständige App. Das Feld zeichnet keine zweite Aktivität auf und interpretiert Runden nicht als abgeschlossene Sätze.

## Test auf der Uhr

1. STFIELD.prg per USB nach GARMIN/APPS kopieren oder SteelFieldBeta.iq als **eigenen Beta-Eintrag für das Feld** (bei vorhandenem Feld als Update) hochladen und über das zugehörige Garmin-Konto installieren.
2. Krafttraining öffnen, UP halten, Aktivitätseinstellungen und Trainingsseiten öffnen. Wenn das Profil Connect-IQ-Felder anbietet, eine eigene Seite mit einem Feld anlegen und unter Connect IQ „Steel Field“ auswählen.
3. Training starten und zur Seite wechseln. Ohne iOS-Nachricht zeigt die große Seite Trainingszeit und Puls aus der Garmin-Aktivität. Bei fehlender Pulsmessung steht dort „Puls --“. LAP und START/STOP bleiben bei Garmin. Nach dem Speichern in Garmin Connect auf eine einzelne Aktivität prüfen.

Die Auswahl im Kraftprofil und der Nachrichtenaustausch sind noch auf echter Hardware zu testen. Kleine Layouts zeigen nur einen Teil der Informationen.

## Protokollentwurf für Steel iOS

Beta-ID für das Connect IQ Mobile SDK: `4b29a6cc-a393-41bf-a2e4-eff415da08bb`. Die frühere Watch-App verwendet eine andere ID und ein anderes Nachrichtenformat. Die iOS-Seite ist noch nicht implementiert.

Beim Timerstart und bei fehlendem aktuellem Stand während des Trainings fordert das Feld mit `{"v":1,"type":"getState"}` den aktuellen Stand an, maximal einmal pro Minute. Das iPhone soll diesen auch bei Änderungen und mindestens einmal pro Minute als Dictionary mit 32-Bit-Ganzzahlen senden.

```json
{"v":1,"type":"state","exercise":"Rudern","at":1780000000,"set":2,"total":4,"reps":10,"grams":52500,"restUntil":0}
```

Das optionale total gibt die Satzzahl der Übung an. at muss pro Aktualisierung steigen und ist die aktuelle Unix-Zeit in Sekunden, restUntil die absolute Endzeit der Pause oder 0. Das Feld ignoriert ältere Nachrichten. Nach 120 Sekunden ohne frische Daten erscheint wieder die Garmin-Trainingszeit und bei ausreichend Platz der Puls. Die iOS-App bleibt für das Bearbeiten der Sätze zuständig. Die Übertragung im Hintergrund ist nicht garantiert.

## Build

Im Ordner field mit dem installierten fr265-Profil und einem eigenen Entwicklerschlüssel ausführen.

```sh
mkdir -p bin
monkeyc -d fr265 -r -f monkey.jungle -y "$CIQ_KEY" -o bin/STFIELD.prg
monkeyc -e -f monkey.jungle -y "$CIQ_KEY" -o bin/SteelFieldBeta.iq
```
