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

S="https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available|area:cities/Amsterdam"
V="https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amsterdam&sc=woning&latitude=52.3676&longitude=4.9041&priceFrom=500&priceTo=1800"
for naam,u,pat,v,a,n in [("mvgmpag","https://ikwilhuren.nu/aanbod/amsterdam",r'page=',200,300,3),("vdl","https://www.vanderlinden.nl/woning-huren/",r'Direct beschikbaar|Onder optie|Binnenkort',900,900,3),
  ("nmg","https://nmgwonen.nl/huur?plaats=amsterdam",r'nmgwonen.nl/woning/',500,1300,2),
  ("schep",S,r'lzenhagensingel',700,900,2),("*schep2",S,r'__NUXT|application/json',50,600,3),("rappange","https://www.rappange.com/huurwoningen",r'/huurwoningen/[a-z]',400,1100,2),
  ("heim","https://heimstaden.com/nl/huurwoningen/?text=Amsterdam",r'huurwoningen/[a-z]',300,800,2),("hoen","https://www.hoen.nl/huurwoningen",r'€|&euro;',500,500,2)]:
    try: toon(naam,haal(u),pat,v,a,n)
    except Exception as e: print("===",naam,type(e).__name__,e)
print("=== vesteda robots", haal("https://www.vesteda.com/robots.txt")[:600].replace("\n"," / "))
t=haal(V)
for m in re.findall(r'src="(/static/[^"]+\.js[^"]*)"',t): print("js",m)
m=re.search(r'"units"|vesteda\.(\w+)\s*=\s*\{"',t); print(m and t[m.start():m.start()+500])
