# Bronnen

Per verhuurder: waar het aanbod staat en hoe je ziet of een woning nog kans maakt. "Browser" betekent dat de pagina zonder JavaScript leeg blijft. Log nergens in en ga niet om een blokkade heen.

## Als WebFetch toestemming vraagt
Meldt WebFetch `PROVENANCE_REQUIRED`, zoek de pagina dan met WebSearch en open de link uit de zoekresultaten. Dat is de route die WebFetch zelf noemt, dus geen omweg. Lukt het zo ook niet, zet de bron dan onder `niet_gelukt`.

Voorbeeld: zoek op "vb&t verhuurmakelaars woningen te huur Amsterdam aanbod". Dat geeft links als https://www.vbtverhuurmakelaars.nl/en/woningen/3. Niet elke lijst staat in de zoekresultaten.

Voor Funda werkt dit ook: een zoekopdracht beperkt tot funda.nl geeft lijsten per plaats, zoals https://www.funda.nl/zoeken/koop/?selected_area=%5B%22amsterdam%22%5D&price=%22-300000%22. Je ziet dan alleen de eerste 15 woningen, en soms een oude kopie. Woningpagina's die in zo'n lijst staan, zijn daarna ook te lezen.

## Snelle controle: begin hier
GitHub leest elk half uur tussen ongeveer 06:00 en 23:00 het aanbod van MVGM, vb&t, Van der Linden, BPD, NMG, Schep en Vesteda (`tools/snel.py`). Het resultaat staat op de branch `snel`:

`git fetch origin snel && git show FETCH_HEAD:snel.json`

- `bronnen`: per verhuurder wanneer de lijst voor het laatst is gelezen. Is dat minder dan 3 uur geleden, dan hoef je die lijst niet zelf te lezen.
- `woningen`: alle woningen binnen het zoekgebied met prijs, oppervlakte, `status` (`open` of `bezet`), `stand` (de tekst van de verhuurder) en `reacties`. Van MVGM staan alleen de nieuwste drie pagina's erin, plus de woningen die al op de site staan.
- `op_site: false` en `status: open`: nog niet nagekeken. Kijk deze woningen elke update als eerste na, en zet ze in `data/woningen.json`, ook als ze afvallen. Dan verdwijnen ze uit "Net gevonden".
- `factor` is door een programma gelezen of is de gebruikelijke eis. Controleer hem op de woningpagina.

## Elke update
| Verhuurder | Aanbod | Lezen | Waar op letten |
|---|---|---|---|
| vb&t | https://vbtverhuurmakelaars.nl/woningen en `/woningen/2` tot en met de laatste pagina | Gewoon | Toont het aantal reacties. Bij 200 of meer kan reageren niet meer. Eis meestal 4 keer de huur, beide inkomens tellen mee, maar het verschilt per eigenaar. Noemt de advertentie geen eis: `[3.5, 4]`. |
| MVGM Wonen | https://ikwilhuren.nu/aanbod/amsterdam, dan `/aanbod/amsterdam/?page=2` en verder; nieuwste eerst. Filter met een browser op prijs en 2+ slaapkamers, dan staat het hele aanbod op 2 pagina's | Browser, want WebFetch geeft een oude kopie; woningpagina gewoon | Status op de woningpagina: Te huur, Gereserveerd, Verhuurd onder voorbehoud. Soms een sluitdatum voor de loting. Lees altijd de inkomenseis in de omschrijving en bekijk de plattegrond: het aantal slaapkamers klopt niet altijd. Zie ook "Regels van MVGM en Bouwinvest". |
| Van der Linden | https://www.vanderlinden.nl/woning-huren/ | Gewoon | Het getal bij het bed-icoon in de lijst is het aantal kamers, niet slaapkamers. Status in de lijst: Binnenkort beschikbaar, Direct beschikbaar, Onder optie, Seniorenwoning. Volgorde van binnenkomst. Eis verschilt per gebouw: vaak 4 keer bij twee volle inkomens, soms 3,5 keer met een half tweede inkomen. Klap "Lees verder" open. Noemt de advertentie geen eis: `[3.5, 4]`. |
| Schep | https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available\|area:cities/Amsterdam en `page=2` | Browser | Alleen woningen met status beschikbaar. Prijs is zonder servicekosten. Eis 3,5 tot 4 keer. |
| Mijn DAK | https://amsterdam.mijndak.nl/Woningaanbod, tabs Middenhuur en Vrije sector; details op `/HuisDetails?PublicatieId=<nummer>` | Browser | "Reageren mogelijk tot", "Huishoudsamenstelling" en "Spelregels". Bijna alle middenhuur heeft hier voorrang voor doorstromers: die woningen overslaan. De tijd volgt de tijdzone van de browser: 22:59 in UTC is 23:59 in Nederland (winter). |
| Eigen Haard | https://www.eigenhaard.nl/te-huur/middenhuur-en-vrije-sector/zoek/ | Gewoon | Het nummer in de link is het PublicatieId op Mijn DAK. Controleer daar of de woning alleen voor gezinnen is. |
| de Alliantie | https://ik-zoek.de-alliantie.nl/huren/middensegmentwoningen | Gewoon | Eis per jaar, 45 keer de huur. |
| BPD Woningfonds | https://hurenbij.bpdwoningfonds.nl/aanbod/ | Gewoon | Toont het aantal aangevraagde bezichtigingen. Eis bij twee huurders 4 keer. |
| Vesteda | https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amsterdam&sc=woning&latitude=52.3676&longitude=4.9041&priceFrom=500&priceTo=1800 | Browser | Labels Gereserveerd, Verhuurd onder voorbehoud, Woningdelen, Sleutelberoepen. Vaste eis bij twee huurders: 4 keer (https://www.vesteda.com/inkomensvoorwaarden). 10% van spaargeld telt mee als jaarinkomen. |
| NMG Wonen | https://nmgwonen.nl/huur?plaats=amsterdam | Browser voor de lijst, details gewoon | Eis 3,5 tot 4 keer, partner telt mee. |

## Regels van MVGM en Bouwinvest
Gecontroleerd op 1 januari 2027.
- MVGM algemeen: 3,5 tot 4 keer de huur, inclusief vakantiegeld. Het tweede inkomen telt meestal half. Van eigen vermogen telt 10% per jaar mee. Van ondernemers wordt 2 maanden waarborg gevraagd. De advertentie gaat voor.
- MVGM: hoogstens 5 aanvragen tegelijk. Met een gratis account kun je pas 48 uur na plaatsing reageren, met een plus-account meteen.
- Bouwinvest verhuurt sinds 2026 alleen nog via MVGM en vb&t. Volgens hun eigen pagina uit 2025 (https://www.wonenbijbouwinvest.nl/faq) vragen ze van twee personen 48 keer de kale huur per jaar en van één persoon 42 keer. Beide inkomens tellen helemaal mee, net als 10% van eigen vermogen. Bij ondernemers geldt het gemiddelde resultaat van 3 jaar.
- Van Bouwinvest zijn onder andere de gebouwen van De Werf op NDSM: Kraanspoor 3 (Ceuta) en Mt. Lincolnweg 14 (Glenlyon). Verwijst een advertentie naar de huurcalculator van Bouwinvest, zet dan `[3.5, 4]` en schrijf in de notitie dat je moet vragen welke factor geldt: het is niet zeker dat MVGM deze eis nog gebruikt.

## Koopwoningen
- Funda (gewoon): https://www.funda.nl/zoeken/koop?selected_area=["amsterdam"]&bedrooms="2-"&floor_area="40-"&availability=["available"]&sort="date_down" met de hoogste vraagprijs als `&price="-..."`. Lees zo ook de plaatsen eromheen, in groepjes, want een te lange link wordt geweigerd: `["zaandam","koog-aan-de-zaan","zaandijk"]`; `["wormerveer","krommenie","oostzaan"]`; `["purmerend","landsmeer","monnickendam"]`; `["broek-in-waterland","amstelveen","diemen"]`; `["duivendrecht","ouderkerk-aan-de-amstel"]`; `["weesp","abcoude","muiden"]`; `["haarlem","hoofddorp"]`; `["badhoevedorp","halfweg","zwanenburg"]`. In de cloudbrowser mogen ze in één link. Detailpagina's geven VvE, erfpacht en clausules.
- de Alliantie (gewoon): https://ik-zoek.de-alliantie.nl/aanbod, let op het label "Voorrang huurders".
- Nieuwbouw: https://www.nieuwbouw-in-amsterdam.nl/projecten/ (Dijkers in Nieuw-West: wonenindijkers.nl)
- Langswater in Osdorp heeft vaak meerdere flats te koop. Een deel van de gebouwen is een coöperatie, kijk dat per woning na.

## Wegwijzer
- Online sinds: staat onderaan de detailpagina van Funda bij "Populariteit" ("Op Funda"). MVGM en BPD tonen geen datum, alleen soms het label "Nieuw".
- Funda: https://www.funda.nl/zoeken/huur?selected_area=["amsterdam"]&price="-1800"&bedrooms="2-"&floor_area="40-"&availability=["available"]&sort="date_down", met `&search_result=2` voor de volgende pagina. Zoek elke woning daarna op bij de verhuurder zelf.
- Pararius staat automatisch uitlezen niet toe.

## Rond Spaklerweg
Kijk hier elke update extra goed naar:
- De Spakler, Spaklerweg 12: via vb&t en soms MVGM. Zit vaak snel aan 200 reacties.
- State, Solitudolaan en Lindenhoeveweg: via MVGM.
- Amstelvlietstraat, Welnastraat en Welnapad: via MVGM, vaak boven € 1.800.

## Een paar keer per week
- REBO: https://www.rebogroep.nl/vestigingen/amsterdam-particulier (browser)
- Hoen: https://www.hoen.nl/huurwoningen
- Rappange: https://www.rappange.com/huurwoningen
- Heimstaden: https://heimstaden.com/nl/huurwoningen/?text=Amsterdam
- Ymere, FRIS en Amstelhoven: nog geen leesbare eigen aanbodpagina gevonden. Blijf zoeken.

## Nieuwbouw en wachtlijsten
- https://www.nieuwbouw-in-amsterdam.nl/projecten/
- Belangstellendenlijsten bij Van der Linden: New West, Timberhouse en Berghaus
- https://apartmentfinder.hureninmix.nl/ (browser)
