# Woningzoeker

Statische site met huurwoningen in Amsterdam. Wordt twee keer per dag bijgewerkt en via GitHub Pages getoond vanaf `main`.

## De site is openbaar
Zet nooit namen, inkomens, spaargeld, winst, huidige woonsituatie, contactgegevens of reacties van verhuurders in deze repo, ook niet in commitberichten. Schrijf in een notitie wat de verhuurder vraagt of wat er onduidelijk is, niet of de zoekers daaraan voldoen.

## Bestanden
- `data/woningen.json`: alle woningen die ooit zijn gevonden. Nooit verwijderen, wel `status` op `weg` zetten.
- `data/updates.json`: het logboek, één item per update.
- `tools/controle.py`: altijd draaien voor een commit. Bij een fout: herstellen, niet pushen.
- `index.html`, `style.css`, `app.js`: niet aanpassen tijdens een gewone update.

## Velden van een woning
- `id`: adres in kleine letters met streepjes, zoals `andoornstraat-11`. Een `id` verandert nooit.
- `stadsdeel`: alleen invullen als de advertentie het noemt of het zeker is, anders `null`.
- `huur`, `service`, `m2`, `slaapkamers`: getallen. `service` en `slaapkamers` zijn `null` als ze niet vermeld zijn.
- `segment`: `middenhuur` (kale huur tot en met € 1.263,32 in 2027) of `vrije sector`.
- `kans`: `goed`, `redelijk` of `klein`. Kijk naar de inkomenseis, voorrangsregels, concurrentie (aantal aanvragen, hoe lang de woning online staat) en onduidelijkheden.
- `rang`: volgorde van slagingskans, 1 is de beste. Loopt zonder gaten door over alle beschikbare woningen en volgt `kans`. Bepaal de rang bij elke update opnieuw. Woningen die `weg` zijn, houden hun laatste rang.
- `inkomenseis`: de eis van de verhuurder als tekst, of `null` als die niet vermeld is. Nooit iets over het inkomen van de zoekers.
- `reageren_via`: waar de reactie echt telt. Voor MVGM Wonen is dat `ikwilhuren.nu`, niet Funda.
- `beschikbaar`, `sluit`: tekst zoals `1 februari 2027`, of `null`.
- `notitie`: één of twee korte zinnen.
- `status`: `beschikbaar` of `weg`. Alleen `weg` als de advertentie dat zegt of niet meer bestaat, niet omdat een site even niet te lezen was.
- `eerst_gezien`, `laatst_gezien`: Nederlandse tijd, `JJJJ-MM-DDTUU:MM`.

## Velden van een update
`tijd`, `samenvatting` (één of twee zinnen, staat groot bovenaan de site), `nieuw` en `weg` (lijsten met id's), `niet_gelukt` (bronnen die niet te lezen waren). Voeg ook een item toe als er niets nieuws is.
