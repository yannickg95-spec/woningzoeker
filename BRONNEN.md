# Bronnen

Per verhuurder: waar het aanbod staat en hoe je ziet of een woning nog kans maakt. "Browser" betekent dat de pagina zonder JavaScript leeg blijft. Log nergens in en ga niet om een blokkade heen.

## Als WebFetch toestemming vraagt
Meldt WebFetch `PROVENANCE_REQUIRED`, zoek de pagina dan met WebSearch en open de link uit de zoekresultaten. Dat is de route die WebFetch zelf noemt, dus geen omweg. Lukt het zo ook niet, zet de bron dan onder `niet_gelukt`.

Voorbeeld: zoek op "vb&t verhuurmakelaars woningen te huur Amsterdam aanbod". Dat geeft links als https://www.vbtverhuurmakelaars.nl/en/woningen/3. Niet elke lijst staat in de zoekresultaten.

## Elke update
| Verhuurder | Aanbod | Lezen | Waar op letten |
|---|---|---|---|
| vb&t | https://vbtverhuurmakelaars.nl/woningen en `/woningen/2` tot en met de laatste pagina | Gewoon | Toont het aantal reacties. Bij 200 of meer kan reageren niet meer. Eis 4 keer de huur, beide inkomens tellen mee. |
| MVGM Wonen | https://ikwilhuren.nu/aanbod/amsterdam, dan `/aanbod/amsterdam/?page=2` en verder; nieuwste eerst. Filter met een browser op prijs en 2+ slaapkamers, dan staat het hele aanbod op 2 pagina's | Browser, want WebFetch geeft een oude kopie; woningpagina gewoon | Status op de woningpagina: Te huur, Gereserveerd, Verhuurd onder voorbehoud. Soms een sluitdatum voor de loting. Eis 3,5 tot 4 keer; het tweede inkomen telt vaak half, soms helemaal. |
| Van der Linden | https://www.vanderlinden.nl/woning-huren/ | Gewoon | Status in de lijst: Binnenkort beschikbaar, Direct beschikbaar, Onder optie, Seniorenwoning. Volgorde van binnenkomst. Eis 3,5 keer de huur bij één inkomen en 4 keer bij twee inkomens, die dan allebei volledig meetellen. |
| Schep | https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available\|area:cities/Amsterdam en `page=2` | Browser | Alleen woningen met status beschikbaar. Prijs is zonder servicekosten. Eis 3,5 tot 4 keer. |
| Mijn DAK | https://amsterdam.mijndak.nl/Woningaanbod, tabs Middenhuur en Vrije sector; details op `/HuisDetails?PublicatieId=<nummer>` | Browser | "Reageren mogelijk tot", "Huishoudsamenstelling" en "Spelregels". Bijna alle middenhuur heeft hier voorrang voor doorstromers: die woningen overslaan. De tijd volgt de tijdzone van de browser: 22:59 in UTC is 23:59 in Nederland (winter). |
| Eigen Haard | https://www.eigenhaard.nl/te-huur/vrije-sector-huur/zoek/ | Gewoon | Het nummer in de link is het PublicatieId op Mijn DAK. Controleer daar of de woning alleen voor gezinnen is. |
| de Alliantie | https://ik-zoek.de-alliantie.nl/huren/middensegmentwoningen | Gewoon | Eis per jaar, 45 keer de huur. |
| BPD Woningfonds | https://hurenbij.bpdwoningfonds.nl/aanbod/ | Gewoon | Toont het aantal aangevraagde bezichtigingen. Eis bij twee huurders 4 keer. |
| Vesteda | https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amsterdam&sc=woning&latitude=52.3676&longitude=4.9041&priceFrom=500&priceTo=1800 | Browser | Labels Gereserveerd, Verhuurd onder voorbehoud, Woningdelen, Sleutelberoepen. Eis 4 keer. |
| NMG Wonen | https://nmgwonen.nl/huur?plaats=amsterdam | Browser voor de lijst, details gewoon | Eis 3,5 tot 4 keer, partner telt mee. |

### Amstelveen
- Van der Linden: dezelfde lijst, zoek op Amstelveen (gebouw Athene aan de Startbaan).
- vb&t: dezelfde lijst, zoek op Amstelveen (onder andere Niagara).
- Schep (browser): https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available|area:cities/Amstelveen (Biesbosch)
- Vesteda (browser): https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amstelveen&sc=woning&latitude=52.3114&longitude=4.8701&priceFrom=500&priceTo=1800 (Westwijkplein, Brink, Melkweg)
- NMG Wonen: https://nmgwonen.nl/huur?plaats=amstelveen
- MVGM: https://ikwilhuren.nu/aanbod/amstelveen toont ook woningen in de buurt; kijk naar de plaatsnaam.
- Funda: dezelfde link als hieronder met `["amstelveen"]`.

## Koopwoningen
- Funda (gewoon): https://www.funda.nl/zoeken/koop?selected_area=["amsterdam","amstelveen"]&bedrooms="2-"&floor_area="40-"&availability=["available"]&sort="date_down" met de hoogste vraagprijs als `&price="-..."`. Detailpagina's geven VvE, erfpacht en clausules.
- de Alliantie (gewoon): https://ik-zoek.de-alliantie.nl/aanbod, let op het label "Voorrang huurders".
- Nieuwbouw: https://www.nieuwbouw-in-amsterdam.nl/projecten/ (Dijkers in Nieuw-West: wonenindijkers.nl)
- Langswater in Osdorp heeft vaak meerdere flats te koop. Een deel van de gebouwen is een coöperatie, kijk dat per woning na.

## Wegwijzer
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
