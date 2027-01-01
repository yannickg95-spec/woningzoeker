"""Proef: mag en kan deze controle de aanbodpagina's lezen? Toont alleen kerngegevens."""
import re, urllib.request, urllib.error, urllib.robotparser, urllib.parse
UA = "Woningzoeker/1.0 (persoonlijke woningzoeker; +https://github.com/yannickg95-spec/woningzoeker)"
URLS = ["https://ikwilhuren.nu/aanbod/amsterdam", "https://vbtverhuurmakelaars.nl/woningen", "https://www.vanderlinden.nl/woning-huren/",
  "https://hurenbij.bpdwoningfonds.nl/aanbod/", "https://nmgwonen.nl/huur?plaats=amsterdam",
  "https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available|area:cities/Amsterdam",
  "https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amsterdam&sc=woning&latitude=52.3676&longitude=4.9041&priceFrom=500&priceTo=1800",
  "https://www.rebogroep.nl/vestigingen/amsterdam-particulier", "https://heimstaden.com/nl/huurwoningen/?text=Amsterdam",
  "https://www.hoen.nl/huurwoningen", "https://www.rappange.com/huurwoningen"]
def haal(u):
    r = urllib.request.Request(u.replace("|", "%7C"), headers={"User-Agent": UA, "Accept-Language": "nl"})
    try:
        with urllib.request.urlopen(r, timeout=30) as a: return a.status, a.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e: return e.code, ""
    except Exception as e: return type(e).__name__, ""
for u in URLS:
    p = urllib.parse.urlsplit(u)
    rs, rt = haal(f"{p.scheme}://{p.netloc}/robots.txt")
    rp = urllib.robotparser.RobotFileParser(); rp.parse(rt.splitlines() if rs == 200 else [])
    mag = rp.can_fetch(UA, u) if rs == 200 else f"robots {rs}"
    s, t = haal(u) if mag in (True, "robots 404") else ("overgeslagen", "")
    titel = (re.search(r"<title[^>]*>(.*?)</title>", t, re.S) or [0, ""])[1].strip()[:60]
    print(f"::notice title={p.netloc}::mag={mag} vertraging={rp.crawl_delay(UA) if rs==200 else None} status={s} lengte={len(t)} euro={t.count('€')+t.count('&euro;')} amsterdam={t.count('Amsterdam')} titel={titel}")
