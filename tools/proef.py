import re, urllib.request
UA = "Woningzoeker/1.0 (persoonlijke woningzoeker; +https://github.com/yannickg95-spec/woningzoeker)"
def haal(u):
    r = urllib.request.Request(u.replace("|", "%7C"), headers={"User-Agent": UA, "Accept-Language": "nl"})
    with urllib.request.urlopen(r, timeout=30) as a: return a.read().decode("utf-8", "replace")
def toon(naam, t, patroon, voor, na, n=2):
    t = re.sub(r"<(script|style|svg)\b.*?</\1>", "", t, flags=re.S) if naam[0] != "*" else t
    t = re.sub(r"\s+", " ", t)
    pos = [m.start() for m in re.finditer(patroon, t)]
    print(f"=== {naam} treffers={len(pos)}")
    for p in pos[:n]: print("---", t[max(0, p-voor):p+na])
for naam, u, pat, v, a in [
  ("mvgm", "https://ikwilhuren.nu/aanbod/amsterdam", r'href="/object/', 900, 1300),
  ("vbt", "https://vbtverhuurmakelaars.nl/woningen", r'href="[^"]*/woning/', 300, 1500),
  ("vdl", "https://www.vanderlinden.nl/woning-huren/", r'€ ?\d', 900, 500),
  ("nmg", "https://nmgwonen.nl/huur?plaats=amsterdam", r'€ ?\d', 900, 500),
  ("schep", "https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available|area:cities/Amsterdam", r'/huur/woningen/', 600, 900),
  ("*schepjs", "https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available|area:cities/Amsterdam", r'Amsterdam|api', 200, 400),
  ("*vesteda", "https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amsterdam&sc=woning&latitude=52.3676&longitude=4.9041&priceFrom=500&priceTo=1800", r'api/|endpoint|data-', 150, 300)]:
    try: toon(naam, haal(u), pat, v, a, 3 if naam[0] != "*" else 6)
    except Exception as e: print("===", naam, type(e).__name__, e)
for u in ["https://hurenbij.bpdwoningfonds.nl/aanbod/", "https://hurenbij.bpdwoningfonds.nl/robots.txt"]:
    try: toon("bpd", haal(u), r'/object/|llow', 600, 900)
    except Exception as e: print("=== bpd", type(e).__name__, e)
