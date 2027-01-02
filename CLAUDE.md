# Woningzoeker

Statische site met huurwoningen in Amsterdam en koopwoningen in en rond Amsterdam. Krijgt elke ochtend een grote update. Nieuwe huurwoningen uit de snelle controle worden overdag elke twee uur nagekeken. Staat online via GitHub Pages, vanaf `main`.

## De site is openbaar
Zet nooit namen, inkomens, spaargeld, winst, huidige woonsituatie, contactgegevens of reacties van verhuurders in deze repo, ook niet in commitberichten. Schrijf in een notitie wat de verhuurder vraagt of wat er onduidelijk is, niet of de zoekers daaraan voldoen.

De site en de app laten zien of iemand aan de huureis voldoet. Dat rekenen ze uit op het apparaat zelf, met bedragen die de gebruiker daar invult. Zet die bedragen of de uitkomst nooit in deze repo.

## Zoekgebied
Huren: alleen Amsterdam, dus niet Amstelveen of andere plaatsen. Kopen: Amsterdam en de plaatsen eromheen, zie hieronder. In Amsterdam geldt voor allebei hetzelfde gebied: heel Amsterdam, behalve:
- stadsdeel Zuidoost: postcodes 1101 tot en met 1108, ook de Bijlmer, Amstel III en Gaasperdam;
- IJburg: postcodes 1086 en 1087, dus Steigereiland, Haveneiland, Rieteilanden, Centrumeiland en Strandeiland.

Zeeburgereiland (postcode 1095) hoort er wel bij. De buurt rond Spaklerweg (Amstelkwartier, Overamstel, Bajeskwartier, postcode 1096) is juist gewenst. Voeg woningen en projecten buiten het zoekgebied niet toe. Controleer de postcode als de buurt niet vermeld is.

Alleen voor kopen ook: Amstelveen, Diemen, Duivendrecht, Ouderkerk aan de Amstel, Weesp, Zaandam, Koog aan de Zaan, Zaandijk, Wormerveer, Krommenie, Oostzaan, Landsmeer, Purmerend, Monnickendam, Broek in Waterland, Badhoevedorp, Halfweg, Zwanenburg, Hoofddorp, Abcoude, Muiden en Haarlem. Dezelfde lijst staat in `tools/controle.py`.

## Geen voorrang voor doorstromers
Voeg geen woningen toe waarbij iemand voorrang krijgt die een sociale huurwoning van een corporatie achterlaat. Dat geldt ook als die voorrang alleen voor huurders van één corporatie is, zoals Ymere of Eigen Haard, en als hij pas lager in de spelregels staat. Lees op Mijn DAK altijd de "Spelregels" en bij andere advertenties de voorwaarden. Blijkt later dat een woning deze voorrang heeft, zet hem dan op `weg`. Staat er niets over voorrang, dan mag de woning blijven. Dezelfde regel geldt voor koopwoningen met voorrang voor sociale huurders, zoals bij de Alliantie.

## Bovengrens voor de inkomenseis
Er geldt een bovengrens voor de inkomenseis van een woning. Die staat bewust niet in deze repo, want de repo is openbaar: hij staat in de opdracht van de update. Zet een woning daarboven niet op de site. Staat er al een, zet hem dan op `weg` met als notitie `Past niet meer bij de zoekopdracht.`. Schrijf nergens dat een eis te hoog is of waar de grens ligt.

### Bij twijfel de gunstigste eis
Is de eis niet zeker, ga dan uit van de gunstigste: `factor` `[3.5, 4]`, `factor_bron` `gebruikelijk` en `tweede_inkomen` `null`, of `100` als bekend is dat het helemaal meetelt. Voor de bovengrens telt dan de laagste factor. Haal een woning nooit weg op een vermoeden. Schrijf in de notitie dat je moet vragen welke factor geldt.

Zeker is een eis alleen als hij in de advertentie staat, of als de verhuurder op zijn eigen site één vaste eis noemt voor al zijn woningen. Dat geldt nu voor Vesteda en BPD Woningfonds.

### Aantal slaapkamers
Noemen de kenmerken 2 slaapkamers, maar de omschrijving of plattegrond maar 1, dan voldoet de woning niet: niet toevoegen, of op `weg` zetten. De regel van de gunstigste eis geldt alleen voor de huureis.

## Koopwoningen
Ruimte-eisen: meer dan 40 m² en minimaal 2 slaapkamers. De hoogste vraagprijs staat in de opdracht van de update. Neem ze over van Funda, want daar houdt de verkopende makelaar de status zelf bij. Niet toevoegen: verhuurde woningen, 55+-woningen en veilingen. Zet een woning op `weg` als er staat: onder bod, onder optie, verkocht onder voorbehoud of verkocht, of als hij niet meer in een volledig gelezen lijst staat.

Zoek bij elke koopwoning uit en zet in de notitie wat opvalt: appartementsrecht of lidmaatschap van een coöperatie (dan zijn er minder banken), kluswoning, reservefonds en onderhoudsplan van de VvE, en wat er na het einde van het erfpachttijdvak gebeurt.

Kluswoningen zijn welkom: begin de notitie dan met "Kluswoning". Heeft een kluswoning vanaf 50 m² maar 1 slaapkamer, neem hem dan alleen mee als de advertentie of plattegrond laat zien dat er een tweede bij kan. Zet `slaapkamers` op 2 en schrijf in de notitie dat de tweede nog gemaakt moet worden.

Let bij huizen van voor 1970 op de fundering, vooral in de Zaanstreek. Zet in de notitie wat de advertentie erover zegt, ook als er niets over staat.

## Belangrijkste regel: kijk bij de verhuurder zelf
Funda en andere verzamelsites zijn alleen een wegwijzer. Een woning kan daar open staan terwijl de verhuurder al gesloten is. Zoek daarom elke woning op bij de verhuurder of makelaar zelf, en controleer daar:
1. de status (te huur, gereserveerd, onder optie, verhuurd onder voorbehoud);
2. het aantal reacties, als dat er staat, en of reageren nog kan;
3. de sluitingsdatum en hoe er gekozen wordt (loting of volgorde van binnenkomst);
4. de inkomenseis, de voorrangsregels en voor wie de woning bedoeld is.

Lang online betekent niet dat er weinig belangstelling is. In `BRONNEN.md` staat per verhuurder waar dit te vinden is.

## Bestanden
- `data/woningen.json`: alle woningen die ooit zijn gevonden. Nooit verwijderen, wel `status` op `weg` zetten.
- `data/koop.json`: alle koopwoningen die ooit zijn gevonden. Ook nooit verwijderen.
- `data/updates.json`: het logboek, één item per update.
- `data/projecten.json`: nieuwbouw en wachtlijsten.
- `tools/controle.py`: altijd draaien voor een commit. Bij een fout: herstellen, niet pushen.
- `BRONNEN.md`: aanvullen als een bron verandert of als er een nieuwe goede bron is.
- `index.html`, `style.css`, `app.js`, `ios/`, `.github/`, `tools/`: niet aanpassen tijdens een gewone update.
- `ios/`: de iPhone-app, die dezelfde bestanden in `data/` leest. Verandert er een veld in `data/` of in `snel.json`, pas dan ook `ios/Woningzoeker/Modellen.swift` aan. De filters en statussen staan dubbel: in `app.js` en in `ios/Woningzoeker/KoopFilter.swift` en `Winkel.swift`.
- `tools/snel.py`: de snelle controle, draait elk half uur via `.github/workflows/snel.yml`. Leest alleen pagina's die dat in `robots.txt` toestaan, zonder in te loggen. Schrijft naar de branch `snel`, nooit naar `main`. Het logboek van GitHub is openbaar. Ziet hij na de laatste update dat een huurwoning weg is, dan verbergen de site en de app hem meteen; zet hem bij de volgende update zelf op `weg`.
- `tools/melding.py`: stuurt via `.github/workflows/melding.yml` een pushmelding zodra `data/updates.json` op `main` verandert.

## Velden van een woning
- `id`: adres in kleine letters met streepjes, zoals `andoornstraat-11`. Een `id` verandert nooit.
- `plaats`: `Amsterdam`. Oudere woningen die `weg` zijn, kunnen nog `Amstelveen` hebben.
- `stadsdeel`: alleen invullen als de advertentie het noemt of het zeker is, anders `null`.
- `huur`, `service`, `m2`, `slaapkamers`: getallen. `service` en `slaapkamers` zijn `null` als ze niet vermeld zijn.
- `segment`: `middenhuur` (kale huur tot en met € 1.263,32 in 2027, of de verhuurder noemt het zelf middenhuur) of `vrije sector`.
- `kans`: `goed`, `redelijk` of `klein`. `goed` mag alleen als de woning bij de verhuurder zelf is gecontroleerd en nog open staat.
- `rang`: volgorde van slagingskans, 1 is de beste. Loopt zonder gaten door over alle beschikbare woningen en volgt `kans`. Bepaal de rang bij elke update opnieuw. Woningen die `weg` zijn, houden hun laatste rang.
- `inkomenseis`: de eis van de verhuurder als tekst, of `null`. Nooit iets over het inkomen van de zoekers.
- `factor`: hoeveel keer de kale huur per maand de verhuurder als bruto maandinkomen vraagt, als `[laagste, hoogste]`. Dus `[4, 4]`, of `[3.5, 4]` bij een marge. Reken een eis per jaar om: 36 keer per jaar is `[3, 3]`, 45 keer is `[3.75, 3.75]`, 48 keer is `[4, 4]`. Bij een vast bedrag dat niet van de huur afhangt: `null`, en het bedrag in `inkomenseis`. Verplicht bij een beschikbare woning zonder vast bedrag. Moet kloppen met `inkomenseis`.
- `factor_bron`: `verhuurder` als de verhuurder de eis zelf noemt, `gebruikelijk` als het de vaste eis uit `BRONNEN.md` is. `null` als `factor` `null` is.
- `tweede_inkomen`: `100` als het tweede inkomen helemaal meetelt, `50` als het half meetelt, `null` als het niet bekend is.
- `reageren_via`: waar de reactie echt telt. Voor MVGM Wonen is dat `ikwilhuren.nu`, niet Funda.
- `link`: de pagina bij de verhuurder. Alleen Funda als er geen andere pagina is.
- `beschikbaar`: tekst zoals `1 februari 2027`, of `null`.
- `sluit`: uiterste moment om te reageren, `JJJJ-MM-DDTUU:MM` in Nederlandse tijd, of `null`. De site verbergt een woning vanzelf na dit moment.
- `reacties`: aantal reacties of aanvragen als getal, of `null` als de verhuurder het niet toont.
- `gecontroleerd`: laatste controle bij de verhuurder zelf, `JJJJ-MM-DDTUU:MM`, of `null` als alleen Funda is bekeken.
- `notitie`: één of twee korte zinnen. Bij `weg`: de reden, die verschijnt in het logboek.
- `status`: `beschikbaar` of `weg`. Alleen `weg` als de verhuurder dat zegt, reageren niet meer kan, de deadline voorbij is, de doelgroep niet past of de woning niet meer in een volledig gelezen lijst staat. Niet omdat een site even niet te lezen was.
- `online_sinds`: de dag waarop de advertentie online kwam, `JJJJ-MM-DD`. Die staat bij de verhuurder of onderaan de detailpagina op Funda ("Op Funda"). Niet vermeld: `null`. Nooit schatten, en ook niet de dag invullen waarop wij hem vonden. Opnieuw te huur: de oude datum laten staan.
- `eerst_gezien`, `laatst_gezien`: Nederlandse tijd, `JJJJ-MM-DDTUU:MM`. Komt de woning uit de snelle controle, neem dan `eerst_gezien` uit `snel.json` over: de site en de app sorteren daarop en tonen hoe lang een woning al online is.

## Velden van een koopwoning
`id` (begint met `koop-`), `adres`, `plaats`, `stadsdeel`, `prijs` (vraagprijs als geheel getal), `m2`, `slaapkamers`, `vve` en `stookkosten` (per maand, of `null` als het niet vermeld is; `vve` is `0` bij een huis zonder VvE), `erfpacht` (korte tekst of `null`), `energielabel`, `bouwjaar`, `makelaar`, `link`, `op_funda` (`JJJJ-MM-DD` of `null`), `rang` (1 = laagste en duidelijkste vaste kosten, zonder gaten; huizen met een onzekere fundering onderaan), `gecontroleerd`, `notitie`, `status`, `eerst_gezien`, `laatst_gezien`.

## Velden van een update
`tijd`, `samenvatting` (één of twee zinnen, staat groot bovenaan de site), `nieuw` en `weg` (lijsten met id's van huur- en koopwoningen), `niet_gelukt` (bronnen die niet te lezen waren). Voeg bij de grote update ook een item toe als er niets nieuws is. `nagekeken`: `true` als de update alleen woningen bevat die de snelle controle al had gemeld; de melding zegt dan dat ze zijn nagekeken. Bij een grote update weglaten.

## Velden van een project
`naam`, `huur`, `woningen`, `stand`, `doen` en `link`, allemaal korte tekst.
