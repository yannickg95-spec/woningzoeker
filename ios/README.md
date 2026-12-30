# Woningzoeker voor iPhone

Leest dezelfde gegevens als de site. GitHub stuurt na elke update een melding, dus er is geen eigen server.

## 1. App op je iPhone
1. Open `ios/Woningzoeker.xcodeproj` in Xcode 16 of nieuwer.
2. Kies bij Signing & Capabilities je eigen team. Is de bundle identifier `nl.woningzoeker.app` al bezet, kies dan een andere.
3. Kies je iPhone en druk op Run.
4. Zet in de app bij Instellingen de meldingen aan en kopieer de toestelcode.

## 2. Sleutel van Apple
Maak op developer.apple.com onder Certificates, Identifiers & Profiles, Keys een sleutel met Apple Push Notifications service (APNs), voor Sandbox & Production. Download het `.p8`-bestand en bewaar het goed, want dat kan maar één keer. Zet het nooit in deze repo.

## 3. Geheimen in GitHub
Settings, Secrets and variables, Actions, New repository secret:

| Naam | Waarde |
|---|---|
| `APNS_KEY` | de hele inhoud van het `.p8`-bestand |
| `APNS_KEY_ID` | de Key ID van de sleutel |
| `APNS_TEAM_ID` | je Team ID |
| `DEVICE_TOKENS` | de toestelcode; twee toestellen met een komma ertussen |

Heb je de bundle identifier veranderd, zet die dan bij Variables als `BUNDLE_ID`.

## 4. Testen
Actions, "Melding naar iPhone", Run workflow. Je krijgt dan een testmelding.

Na opnieuw installeren kan de toestelcode veranderen. Komt er niets meer binnen, vergelijk hem dan met `DEVICE_TOKENS`.
