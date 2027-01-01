#!/usr/bin/env python3
"""Snelle controle: kijkt elk half uur of er bij de verhuurders iets nieuws of veranderds is.

Draait op GitHub via .github/workflows/snel.yml. Leest alleen openbare aanbodpagina's die dat in robots.txt
toestaan, zonder in te loggen. Slaat het resultaat op in snel.json op de branch `snel` en stuurt een melding.

Gebruik: snel.py --map <map met snel.json> [--droog] [--toon]
"""
import argparse
import datetime
import html
import json
import os
import pathlib
import re
import socket
import subprocess
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import urllib.robotparser
import zoneinfo

WORTEL = pathlib.Path(__file__).resolve().parent.parent
AGENT = "Woningzoeker/1.0 (persoonlijke woningzoeker; +https://github.com/yannickg95-spec/woningzoeker)"
ZONE = zoneinfo.ZoneInfo("Europe/Amsterdam")
HOOGSTE_HUUR = 1800
# Woningen voor woningdelers, zie CLAUDE.md.
DELEN = re.compile(r"^cruquiusweg (85|87)\b", re.I)
IJBURG = re.compile(r"^(bert haanstrakade|krijn taconiskade|pieter holmplein|ijburglaan|haveneiland|eva besnyostraat|cas oorthuyskade)\b", re.I)
DOELGROEP = re.compile(r"senior|55\s?\+|65\s?\+|student|zorgwoning|woningdelen|parkeer|garage", re.I)
VOORRANG = re.compile(r"sociale (huur)?woning[^.]{0,60}(achterla|vrijkom|leeg)|doorstro(om|mer)", re.I)


def nu():
    return datetime.datetime.now(ZONE)


# GitHub heeft geen IPv6, en een deel van de verhuurders biedt dat wel aan.
_zoek_adres = socket.getaddrinfo
socket.getaddrinfo = lambda host, poort, familie=0, *rest, **kw: _zoek_adres(host, poort, socket.AF_INET, *rest, **kw)

_robots = {}


def mag(url):
    deel = urllib.parse.urlsplit(url)
    basis = f"{deel.scheme}://{deel.netloc}"
    if basis not in _robots:
        regels = urllib.robotparser.RobotFileParser()
        try:
            regels.parse(_open(basis + "/robots.txt").splitlines())
        except urllib.error.HTTPError as e:
            if e.code != 404:
                raise
            regels.parse([])
        _robots[basis] = regels
    return _robots[basis].can_fetch(AGENT, url)


def _open(url):
    vraag = urllib.request.Request(url.replace("|", "%7C").replace(" ", "%20"), headers={"User-Agent": AGENT, "Accept-Language": "nl"})
    for poging in (1, 2):
        try:
            with urllib.request.urlopen(vraag, timeout=40) as antwoord:
                return antwoord.read().decode("utf-8", "replace")
        except urllib.error.HTTPError:
            raise  # een weigering accepteren we meteen
        except (urllib.error.URLError, TimeoutError):
            if poging == 2:
                raise
            time.sleep(5)


def pagina(url, browser=False):
    if not mag(url):
        raise RuntimeError("robots.txt staat dit niet toe")
    time.sleep(1)
    if not browser:
        return _open(url)
    uit = subprocess.run(["google-chrome", "--headless=new", "--disable-gpu", "--no-sandbox", "--lang=nl", "--virtual-time-budget=20000",
                          "--timeout=30000", "--dump-dom", url], capture_output=True, text=True, timeout=90)
    return uit.stdout


def schoon(stuk):
    stuk = re.sub(r"<(script|style|svg)\b.*?</\1>|<!--.*?-->", " ", stuk, flags=re.S)
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", stuk))).strip()


def getal(tekst):
    m = re.search(r"\d[\d.]*(,\d+)?", tekst or "")
    return float(m.group().replace(".", "").replace(",", ".")) if m else None


def prijs(tekst):
    m = re.search(r"€\s*(\d[\d.]*(?:,\d\d)?)", tekst)
    return round(getal(m.group(1))) if m else None


def maat(tekst):
    m = re.search(r"(\d+(?:,\d+)?)\s*m\s?(?:²|2\b)", tekst)
    return round(getal(m.group(1))) if m else None


def naam_id(adres):
    kaal = unicodedata.normalize("NFKD", adres).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "-", kaal).strip("-")


def woning(verhuurder, adres, plaats, link, huur, m2, slaapkamers, status, **extra):
    adres = re.sub(r"\s+", " ", adres).strip()
    return {"id": naam_id(adres), "adres": adres, "plaats": plaats.strip(), "postcode": None, "verhuurder": verhuurder, "huur": huur, "m2": m2,
            "slaapkamers": slaapkamers, "status": "open" if status else "bezet", "stand": None, "reacties": None, "online_sinds": None,
            "sluit": None, "link": link, **extra}


# Bronnen. Elke functie geeft alle woningen uit de lijst terug, ook die buiten de zoekopdracht.

def mvgm():
    lijst = []
    for nummer in range(1, 4):
        t = pagina("https://ikwilhuren.nu/aanbod/amsterdam" + (f"/?page={nummer}" if nummer > 1 else ""))
        for kaart in t.split('class="card card-woning')[1:]:
            link = re.search(r'href="(/object/[^"]+)"[^>]*>(.*?)</a>', kaart, re.S)
            plaats = re.search(r"<span>\s*(\d{4})\s?([A-Z]{2})\s+([^<]+?)(?:\s+-\s+[\d,.]+\s*Km\.?)?\s*</span>", kaart)
            if not link or not plaats:
                continue
            kaal = schoon(kaart)
            stand = re.search(r'status-dot[^>]*></span>\s*([^<]+?)\s*</span>', kaart)
            stand = stand.group(1) if stand else "Te huur"
            slk = re.search(r"(\d+) slaapkamer", kaal)
            dagen = re.search(r"Sinds ([\d.]+) dagen online", kaart)
            adres = re.sub(r"^(Appartement|Woonhuis|Eengezinswoning|Maisonnette|Studio|Parkeerplaats|Penthouse|Benedenwoning|Bovenwoning)\s+", "", schoon(link.group(2)))
            lijst.append(woning("MVGM Wonen", adres, plaats.group(3), "https://ikwilhuren.nu" + link.group(1), prijs(kaal), maat(kaal),
                                int(slk.group(1)) if slk else None, stand == "Te huur", stand=stand, postcode=plaats.group(1) + plaats.group(2),
                                online_sinds=(nu() - datetime.timedelta(days=float(dagen.group(1)))).date().isoformat() if dagen else None))
    return lijst


def vbt():
    lijst = []
    for nummer in range(1, 13):
        t = pagina("https://vbtverhuurmakelaars.nl/woningen" + (f"/{nummer}" if nummer > 1 else ""))
        kaarten = re.findall(r'<a href="(/woning/[^"]+)" class="property[^"]*">(.*?)</a>', t, re.S)
        for link, kaart in kaarten:
            stuk = re.search(r'class="items"><div>(.*?)</div><span class="normal">(.*?)</span>', kaart, re.S)
            if not stuk:
                continue
            rij = {schoon(a): schoon(b) for a, b in re.findall(r"<tr><td>(.*?)</td>\s*<td>(.*?)</td>", kaart, re.S)}
            stand = re.search(r'class="status[^"]*">(.*?)</span>', kaart, re.S)
            stand = schoon(stand.group(1)) if stand else "Beschikbaar"
            reacties = getal(rij.get("Aantal reacties"))
            kamers = getal(rij.get("Kamers"))
            lijst.append(woning("vb&t", schoon(stuk.group(2)), schoon(stuk.group(1)), "https://vbtverhuurmakelaars.nl" + link, prijs(schoon(kaart)),
                                maat(rij.get("Woonoppervlakte", "")), int(kamers) - 1 if kamers else None,
                                stand == "Beschikbaar" and (reacties or 0) < 200, stand=stand, reacties=int(reacties) if reacties is not None else None))
        if len(kaarten) < 12:
            break
    return lijst


def vanderlinden():
    lijst = []
    t = pagina("https://www.vanderlinden.nl/woning-huren/")
    for kaart in t.split('class="woninginfo"')[1:]:
        link = re.search(r'href="(/huurwoning/[^"]+)"', kaart)
        adres = re.search(r"<strong>(.*?)</strong>", kaart, re.S)
        plaats = re.search(r"fa-location-dot\"></i>\s*([^<]+)", kaart)
        if not link or not adres or not plaats:
            continue
        kaart = kaart.split('class="woninginfo"')[0]
        stand = re.search(r'class="fotolabel">(.*?)</div>', kaart, re.S)
        stand = schoon(stand.group(1)) if stand else "Direct beschikbaar"
        slk = re.search(r'kiko-bedroom"></span>\s*(\d+)', kaart)  # ondanks de naam is dit het aantal kamers
        open_ = "beschikbaar" in stand.lower() and not DOELGROEP.search(schoon(kaart))
        lijst.append(woning("Van der Linden", schoon(adres.group(1)), schoon(plaats.group(1)), "https://www.vanderlinden.nl" + link.group(1),
                            prijs(schoon(kaart)), maat(schoon(kaart)), int(slk.group(1)) - 1 if slk else None, open_, stand=stand))
    return lijst


def bpd():
    lijst = []
    t = pagina("https://hurenbij.bpdwoningfonds.nl/aanbod/")
    for kaart in t.split('class="card card-result-list')[1:]:
        link = re.search(r'href="(/object/[^"]+)"[^>]*>(.*?)</a>', kaart, re.S)
        plaats = re.search(r'class="card-text">(.*?)</div>', kaart, re.S)
        huur = re.search(r'object-price.*?class="value[^"]*">(.*?)</span>', kaart, re.S)
        if not link or not plaats or not huur:
            continue
        slk = re.search(r'object-rooms.*?class="value[^"]*">\s*(\d+)', kaart, re.S)
        vraag = re.search(r"(\d+)x bezichtigingen aangevraagd", kaart)
        bezet = re.search(r"gereserveerd|verhuurd|onder optie", schoon(kaart), re.I)
        lijst.append(woning("BPD Woningfonds", schoon(link.group(2)), schoon(plaats.group(1)), "https://hurenbij.bpdwoningfonds.nl" + link.group(1),
                            round(getal(schoon(huur.group(1)))), maat(schoon(kaart)), int(slk.group(1)) if slk else None, not bezet,
                            stand=bezet.group().capitalize() if bezet else "Te huur", reacties=int(vraag.group(1)) if vraag else None))
    return lijst


def nmg():
    lijst = []
    t = re.sub(r"<svg\b.*?</svg>", "", pagina("https://nmgwonen.nl/huur?plaats=amsterdam"), flags=re.S)
    for kaart in re.findall(r'<article class="house huur.*?</article>', t, re.S):
        link = re.search(r'href="(https://nmgwonen\.nl/woning/([^"/]+)/)"', kaart)
        if not link or not link.group(2).startswith("amsterdam-"):
            continue
        kop = re.search(r"<h\d[^>]*>(.*?)</h\d>", kaart, re.S)
        kaal = schoon(kaart)
        adres = schoon(kop.group(1)) if kop else link.group(2)[10:].replace("-", " ").title()
        kamers = re.search(r'house__icon--door">\s*</span>\s*<span[^>]*>\s*(\d+)', kaart)
        bezet = re.search(r"verhuurd|onder optie|gereserveerd", kaal, re.I)
        lijst.append(woning("NMG Wonen", re.sub(r",?\s*Amsterdam$", "", adres), "Amsterdam", link.group(1), prijs(kaal), maat(kaal),
                            int(kamers.group(1)) - 1 if kamers else None, not bezet, stand=bezet.group().capitalize() if bezet else "Te huur"))
    return lijst


def schep():
    lijst = []
    for nummer in (1, 2, 3):
        t = pagina(f"https://zoeken.schepvastgoedmanagers.nl/huur/woningen?order=-published_at&page={nummer}&filter=stage:available|area:cities/Amsterdam", browser=True)
        kaarten = re.findall(r'<a [^>]*href="(/huur/woningen/[^"]+)"[^>]*class="app-link offer-card__content">(.*?)</a>', t, re.S)
        for link, kaart in kaarten:
            kop = re.search(r'class="offer-card__title[^"]*">(.*?)</div>', kaart, re.S)
            plaats = re.search(r"(\d{4})\s?([A-Z]{2}),\s*([^<]+)<", kaart)
            if not kop or not plaats:
                continue
            delen = [schoon(d) for d in re.findall(r'class="property__details--item">(.*?)</span>', kaart, re.S)]
            slk = [d for d in delen if re.fullmatch(r"\d", d)]
            lijst.append(woning("Schep", schoon(kop.group(1)), plaats.group(3).title(), "https://zoeken.schepvastgoedmanagers.nl" + link, prijs(schoon(kaart)),
                                min((maat(d) for d in delen if maat(d)), default=None), int(slk[-1]) if slk else None, True, stand="Beschikbaar",
                                postcode=plaats.group(1) + plaats.group(2)))
        if len(kaarten) < 12:
            break
    return lijst


def vesteda():
    lijst = []
    t = pagina("https://www.vesteda.com/nl/woning-zoeken?placeType=1&radius=5&s=Amsterdam&sc=woning&latitude=52.3676&longitude=4.9041&priceFrom=500&priceTo=1800", browser=True)
    for kaart in t.split('class="o-card--listview-container"')[1:]:
        link = re.search(r'href="(/nl/huurwoningen-[^"]+)"', kaart)
        kop = re.search(r"<h3[^>]*>(.*?)</h3>", kaart, re.S)
        if not link or not kop:
            continue
        kaal = schoon(kaart)
        slk = re.search(r"slaapkamer\(s\)\s*(\d+)", kaal)
        m2 = re.search(r"Woonoppervlakte\s*(\d+)", kaal)
        bezet = re.search(r"gereserveerd|verhuurd onder voorbehoud|woningdelen|sleutelberoep\w*|voorrang verlaten sociale huurwoning|50\+|senioren", kaal, re.I)
        naam, _, plaats = schoon(kop.group(1)).partition(",")
        if not plaats:
            plaats = "Amsterdam" if re.search(r"-amsterdam-\d+$", link.group(1)) else "elders"
            naam = re.sub(r"\s+Amsterdam$", "", naam)
        lijst.append(woning("Vesteda", naam, plaats, "https://www.vesteda.com" + link.group(1), prijs(kaal), int(m2.group(1)) if m2 else None,
                            int(slk.group(1)) if slk else None, not bezet, stand=bezet.group().capitalize() if bezet else "Te huur"))
    return lijst


BRONNEN = {"MVGM Wonen": mvgm, "vb&t": vbt, "Van der Linden": vanderlinden, "BPD Woningfonds": bpd, "NMG Wonen": nmg, "Schep": schep, "Vesteda": vesteda}

# Huureis als de advertentie er geen noemt: (laagste factor, hoogste factor, deel van het tweede inkomen).
# Is de eis niet zeker, dan begint de marge bij de gunstigste. Alleen Vesteda en BPD hebben een vaste eis, zie BRONNEN.md.
EISEN = {"MVGM Wonen": (3.5, 4, None), "vb&t": (3.5, 4, 100), "Van der Linden": (3.5, 4, 100), "BPD Woningfonds": (4, 4, 100), "NMG Wonen": (3.5, 4, 100),
         "Schep": (3.5, 4, None), "Vesteda": (4, 4, 100)}


def lees_eis(w, t):
    """Zoekt de huureis op de woningpagina, anders geldt de gebruikelijke eis van de verhuurder."""
    laag, hoog, tweede = EISEN[w["verhuurder"]]
    bron = "gebruikelijk"
    zinnen = [z for z in re.split(r"(?<=[a-z)])[.!?]\s+|(?<=\d)\.\s+(?=[A-Z])", t) if re.search(r"inkomen", z, re.I)]
    for zin in zinnen:
        m = re.search(r"(\d{1,2}(?:,\d{1,2})?)\s*(?:maal|keer|x|×)", zin, re.I)
        if m:
            keer = getal(m.group(1))
            keer = keer / 12 if 30 <= keer <= 60 else keer
            if 2.5 <= keer <= 5:
                laag = hoog = round(keer, 2)
                bron = "verhuurder"
                break
    alles = " ".join(zinnen)
    if re.search(r"tweede inkomen[^.]{0,60}(100 ?(%|procent)|volledig|helemaal)|beide inkomens[^.]{0,40}(100|volledig)", alles, re.I):
        tweede = 100
    elif re.search(r"50 ?(%|procent)[^.]{0,40}tweede|tweede[^.]{0,60}(50 ?(%|procent)|de helft)", alles, re.I):
        tweede = 50
    w.update(factor=[laag, hoog], factor_bron=bron, tweede_inkomen=tweede)


def past(w):
    """Of de woning binnen het zoekgebied en de ruimte-eisen valt."""
    cijfers = int(w["postcode"][:4]) if w["postcode"] else None
    return (w["plaats"].lower() == "amsterdam" and w["huur"] is not None and 300 <= w["huur"] <= HOOGSTE_HUUR
            and w["m2"] is not None and w["m2"] > 40 and (w["slaapkamers"] is None or w["slaapkamers"] >= 2)
            and not (cijfers and (1101 <= cijfers <= 1108 or cijfers in (1086, 1087))) and not IJBURG.match(w["adres"]) and not DELEN.match(w["adres"]))


def verdiep(w):
    """Leest de woningpagina: doelgroep, voorrang, inkomenseis en sluitdatum. Geeft False als de woning afvalt."""
    try:
        t = schoon(pagina(w["link"], browser=w["verhuurder"] in ("Schep", "Vesteda")))
    except Exception as e:
        print(f"{w['adres']}: woningpagina niet gelezen ({type(e).__name__})")
        lees_eis(w, "")
        return True
    if w["verhuurder"] == "MVGM Wonen":
        t = t.split("Omschrijving", 1)[-1].split("Plattegronden")[0].split("Vergelijkbare huurwoningen")[0]
    code = re.search(r"\b(1\d{3})\s?([A-Z]{2})\b", t)
    if code and not w["postcode"]:
        w["postcode"] = code.group(1) + code.group(2)
    slk = re.search(r"\bslaapkamers?:?\s+(\d)\b(?!\s*(?:m2|m²|e\b))", t, re.I) or re.search(r"(?<!m2 )(?<!m )\b(\d)\s+slaapkamers?\b", t, re.I)
    if slk and w["slaapkamers"] is None:
        w["slaapkamers"] = int(slk.group(1))
    if w["slaapkamers"] is not None and re.search(r"\b(2-kamer|tweekamer|met (1|één|een) slaapkamer)", t, re.I):
        w["let_op"] = "De omschrijving noemt 1 slaapkamer. Kijk op de plattegrond."
    lees_eis(w, t)
    return past(w) and not VOORRANG.search(t) and not re.search(r"alleen voor (senioren|gezinnen|studenten)|55\s?\+|65\s?\+", t, re.I)


def volg_verdwenen(eerder, lijst, op_site):
    """Woningen van de site die niet meer in een volledig gelezen lijst staan. Pas na twee keer missen zijn ze echt weg."""
    gezien, actief = {w["link"] for w in lijst}, {w["link"] for w in op_site}
    uit = []
    for w in eerder:
        if w["link"] in actief and w["link"] not in gezien:
            w = {**w, "gemist": w.get("gemist", 0) + 1}
            if w["gemist"] >= 2:
                w["status"], w["stand"] = "bezet", "Niet meer online"
            uit.append(w)
    return uit


def heropend(oud):
    """Of een afgevallen woning alleen tijdelijk bezet was en dus weer interessant kan zijn."""
    n = oud["notitie"].lower()
    return bool(re.search(r"gereserveerd|onder optie|verhuurd|gesloten|200 reacties", n)) and not re.search(r"zoekopdracht|gaan voor|voorrang|gezin|zoekgebied", n)


def euro(bedrag):
    return "€ " + f"{bedrag:,.0f}".replace(",", ".")


def vergelijk(oud, gevonden, bekend):
    """Geeft (nieuwe stand, nieuw gevonden, veranderd)."""
    eerder = {w["link"]: w for w in oud}
    op_link = {w["link"].rstrip("/"): w for w in bekend}
    op_id = {w["id"]: w for w in bekend}
    tijd = nu().strftime("%Y-%m-%dT%H:%M")
    stand, nieuw, veranderd = [], [], []
    for w in gevonden:
        vorige = eerder.get(w["link"])
        site = op_link.get(w["link"].rstrip("/")) or op_id.get(w["id"])
        w["eerst_gezien"] = vorige["eerst_gezien"] if vorige else tijd
        if vorige:
            w.update({v: vorige[v] for v in ("postcode", "slaapkamers", "sluit", "online_sinds", "factor", "factor_bron", "tweede_inkomen", "let_op", "afgekeurd") if w.get(v) is None and vorige.get(v) is not None})
            # Stond hij eerder niet open en nu wel, dan telt dat als nieuw aanbod.
            w["weer_open"] = vorige.get("weer_open") if w["status"] != "open" or vorige["status"] == "open" else tijd
        w["op_site"] = bool(site)
        if site and site["status"] == "beschikbaar":
            if vorige and vorige["status"] != w["status"]:
                veranderd.append(w)
        elif w["status"] == "open" and (not vorige or vorige["status"] != "open") and (not site or heropend(site)):
            if verdiep(w):
                w["op_site"] = False
                nieuw.append(w)
            else:
                w["afgekeurd"] = True
        elif vorige and site and heropend(site):
            w["op_site"] = vorige.get("op_site", True)
        stand.append(w)
    return stand, nieuw, veranderd


def meldingen(nieuw, veranderd):
    uit = []
    for w in nieuw[:4]:
        slk = f", {w['slaapkamers']} slaapkamers" if w["slaapkamers"] else ", slaapkamers onbekend"
        druk = f" Al {w['reacties']} reacties." if w["reacties"] is not None else ""
        laag, hoog = (euro(w["huur"] * f) for f in w["factor"])
        uit.append((f"Nieuw bij {w['verhuurder']}: {w['adres']}", f"{euro(w['huur'])} huur, {w['m2']} m²{slk}. Huureis: {laag if laag == hoog else f'{laag} tot {hoog}'} per maand.{druk}", w["id"], True))
    if len(nieuw) > 4:
        uit.append((f"Nog {len(nieuw) - 4} nieuwe huurwoningen", "Open de app om ze te bekijken.", None, False))
    for w in veranderd[:4]:
        kop = f"{w['adres']} is weer te huur" if w["status"] == "open" else f"{w['adres']}: {(w['stand'] or 'niet meer beschikbaar').lower()}"
        uit.append((kop, f"{w['verhuurder']} heeft de status veranderd.", w["id"], w["status"] == "open"))
    return uit


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--map", required=True)
    p.add_argument("--droog", action="store_true")
    p.add_argument("--toon", action="store_true")
    a = p.parse_args()
    bestand = pathlib.Path(a.map) / "snel.json"
    eerste_keer = not bestand.exists()
    oud = {"woningen": [], "bronnen": {}} if eerste_keer else json.loads(bestand.read_text())
    bekend = json.loads((WORTEL / "data" / "woningen.json").read_text())
    tijd = nu().strftime("%Y-%m-%dT%H:%M")
    bronnen, gevonden, nieuwe_bronnen = {}, [], set()
    for naam, lees in BRONNEN.items():
        vorige = oud["bronnen"].get(naam)
        if not vorige:
            nieuwe_bronnen.add(naam)
        try:
            lijst = lees()
            if not lijst:
                raise RuntimeError("lege lijst")
            bronnen[naam] = {"gelezen": tijd, "aantal": len(lijst), "fout": None}
            passend = {w["link"]: w for w in lijst if past(w)}
            gevonden += passend.values()
            if naam == "MVGM Wonen":  # van MVGM lezen we alleen de nieuwste pagina's: oudere woningen blijven staan
                gevonden += volg_mvgm([w for w in oud["woningen"] if w["verhuurder"] == naam and w["link"] not in passend],
                                      [w for w in bekend if w["status"] == "beschikbaar" and w["link"].startswith("https://ikwilhuren.nu/") and w["link"] not in passend])
            else:  # van de andere verhuurders lezen we de hele lijst
                gevonden += volg_verdwenen([w for w in oud["woningen"] if w["verhuurder"] == naam], lijst, [w for w in bekend if w["status"] == "beschikbaar"])
            print(f"{naam}: {len(lijst)} gelezen, {len(passend)} passend")
        except Exception as e:
            fout = f"{type(e).__name__}: {e}"[:120]
            bronnen[naam] = {"gelezen": (vorige or {}).get("gelezen"), "aantal": (vorige or {}).get("aantal"), "fout": fout}
            gevonden += [w for w in oud["woningen"] if w["verhuurder"] == naam]
            print(f"::warning title={naam}::niet gelezen: {fout}")
    stand, nieuw, veranderd = vergelijk(oud["woningen"], gevonden, bekend)
    nieuw.sort(key=lambda w: w["huur"])
    # De eerste keer dat een bron gelezen wordt, is alles nieuw. Stuur daar geen meldingen over.
    # Is het geheim INKOMENSGRENS ingesteld, dan komen er geen meldingen over woningen met een hogere eis.
    # Het logboek van GitHub is openbaar: schrijf daarom nergens welke woning om die reden is overgeslagen.
    grens = getal(os.environ.get("INKOMENSGRENS", "")) or float("inf")
    te_melden = [w for w in nieuw if w["verhuurder"] not in nieuwe_bronnen and w["huur"] * w["factor"][0] <= grens]
    for w in stand if a.toon else nieuw + veranderd:
        print(f"{'NIEUW' if w in nieuw else 'ANDERS' if w in veranderd else '     '} {w['verhuurder']}: {w['adres']} {w['postcode']} {euro(w['huur'])} {w['m2']} m2 slk={w['slaapkamers']} "
              f"{w['stand']} reacties={w['reacties']} online={w['online_sinds']} op_site={w['op_site']} eis={w.get('factor')}/{w.get('factor_bron')}/{w.get('tweede_inkomen')} {w.get('let_op') or ''} {w['link']}")
    bestand.parent.mkdir(parents=True, exist_ok=True)
    bestand.write_text(json.dumps({"tijd": tijd, "bronnen": bronnen, "woningen": stand}, ensure_ascii=False, indent=1) + "\n")
    berichten = meldingen(te_melden, veranderd)
    if a.droog:
        for titel, tekst, _, _ in berichten:
            print("Melding:", titel, "|", tekst)
    if a.droog or not berichten:
        return 0
    sys.path.insert(0, str(WORTEL / "tools"))
    import melding
    waarden = [os.environ.get(n, "").strip() for n in ("APNS_KEY", "APNS_KEY_ID", "APNS_TEAM_ID", "BUNDLE_ID", "DEVICE_TOKENS")]
    if not all(waarden):
        print("De meldingen zijn nog niet ingesteld.")
        return 0
    toestellen = [t.strip() for t in waarden[4].replace("\n", ",").split(",") if t.strip()]
    return 1 if sum(melding.verstuur(melding.bericht(*b), *waarden[:4], toestellen) for b in berichten) else 0


def volg_mvgm(eerder, op_site):
    """Haalt de status op van woningen die niet meer op de eerste pagina's staan."""
    uit = []
    links = {w["link"]: w for w in eerder}
    for w in op_site:
        if w["link"] not in links:
            links[w["link"]] = woning("MVGM Wonen", w["adres"], w["plaats"], w["link"], round(w["huur"]), round(w["m2"]), w["slaapkamers"], True, online_sinds=w["online_sinds"])
    actief = {w["link"] for w in op_site}
    for link, w in links.items():
        if link not in actief and w["status"] != "open" and w["eerst_gezien"][:10] < (nu() - datetime.timedelta(days=30)).date().isoformat():
            continue
        w = dict(w)
        try:
            t = schoon(pagina(link))
            stand = re.search(r"\bStatus (Te huur|Gereserveerd|Verhuurd onder voorbehoud|Verhuurd|Onder optie)", t)
            if not stand:
                continue
            w["stand"], w["status"] = stand.group(1), "open" if stand.group(1) == "Te huur" else "bezet"
            sluit = re.search(r"sluit op (\d\d:\d\d) (\d\d)-(\d\d)", t)
            if sluit:
                jaar = nu().year + (1 if int(sluit.group(3)) < nu().month - 6 else 0)
                w["sluit"] = f"{jaar}-{sluit.group(3)}-{sluit.group(2)}T{sluit.group(1)}"
        except urllib.error.HTTPError as e:
            if e.code not in (404, 410):
                uit.append(w)
                continue
            w["stand"], w["status"] = "Niet meer online", "bezet"
        uit.append(w)
    return uit


if __name__ == "__main__":
    sys.exit(main())
