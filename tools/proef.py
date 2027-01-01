import re, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import snel
S="https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page=1&filter=stage:available|area:cities/Amsterdam"
V="https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amsterdam&sc=woning&latitude=52.3676&longitude=4.9041&priceFrom=500&priceTo=1800"
for n,u,p in (("schep",S,r"/huur/woningen/[a-z0-9]"),("vesteda",V,r"/huurwoningen?[^\"]*amsterdam|/nl/huurwoning")):
    try:
        t=re.sub(r"\s+"," ",re.sub(r"<(script|style|svg)\b.*?</\1>","",snel.pagina(u,True),flags=re.S)); pos=[m.start() for m in re.finditer(p,t)]
        print("===",n,len(t),"euro",t.count("€"),"treffers",len(pos))
        for x in pos[:2]: print("---",t[max(0,x-500):x+1500])
        if not pos: print(snel.schoon(t)[:800])
    except Exception as e: print("===",n,type(e).__name__,e)
