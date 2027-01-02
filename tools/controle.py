#!/usr/bin/env python3
"""Controleert de data voordat er gepusht wordt. Stopt met foutcode 1 bij een probleem."""
import json
import pathlib
import re
import sys

DATA = pathlib.Path(__file__).resolve().parent.parent / "data"
VELDEN = {"id", "adres", "plaats", "stadsdeel", "huur", "service", "m2", "slaapkamers", "segment", "kans", "rang", "inkomenseis",
          "factor", "factor_bron", "tweede_inkomen",
          "verhuurder", "reageren_via", "link", "beschikbaar", "sluit", "reacties", "gecontroleerd", "notitie", "status",
          "eerst_gezien", "laatst_gezien", "online_sinds"}
TIJD = re.compile(r"\d{4}-\d\d-\d\dT\d\d:\d\d")
# De site is openbaar: deze woorden horen er nooit in te staan.
PRIVE = re.compile(r"spaargeld|jullie inkomen|jouw inkomen|zzp|loondienst|jaarloon|\bwinst\b|\bbsn\b|@", re.I)

fouten = []
woningen = json.loads((DATA / "woningen.json").read_text())
updates = json.loads((DATA / "updates.json").read_text())

koop = json.loads((DATA / "koop.json").read_text())
KOOPVELDEN = {"id", "adres", "plaats", "stadsdeel", "prijs", "m2", "slaapkamers", "vve", "stookkosten", "erfpacht", "energielabel", "bouwjaar",
              "makelaar", "link", "op_funda", "rang", "gecontroleerd", "notitie", "status", "eerst_gezien", "laatst_gezien"}

KOOPPLAATSEN = {"Amsterdam", "Amstelveen", "Diemen", "Duivendrecht", "Ouderkerk aan de Amstel", "Weesp", "Zaandam", "Koog aan de Zaan", "Zaandijk",
                "Wormerveer", "Krommenie", "Oostzaan", "Landsmeer", "Purmerend", "Monnickendam", "Broek in Waterland", "Badhoevedorp", "Halfweg",
                "Zwanenburg", "Hoofddorp", "Abcoude", "Muiden", "Haarlem"}

ids = [w.get("id") for w in woningen + koop]
if len(ids) != len(set(ids)):
    fouten.append("dubbele id in woningen.json of koop.json")
for w in woningen:
    n = w.get("id", "?")
    if set(w) != VELDEN:
        fouten.append(f"{n}: velden wijken af: {set(w) ^ VELDEN}")
        continue
    if w["plaats"] not in ("Amsterdam", "Amstelveen"):
        fouten.append(f"{n}: onbekende plaats")
    if w["status"] == "beschikbaar" and w["plaats"] != "Amsterdam":
        fouten.append(f"{n}: alleen Amsterdam hoort bij het zoekgebied")
    if w["segment"] not in ("middenhuur", "vrije sector"):
        fouten.append(f"{n}: onbekend segment")
    if w["kans"] not in ("goed", "redelijk", "klein"):
        fouten.append(f"{n}: onbekende kans")
    if w["status"] not in ("beschikbaar", "weg"):
        fouten.append(f"{n}: onbekende status")
    if not str(w["link"]).startswith("https://"):
        fouten.append(f"{n}: link moet met https:// beginnen")
    if not isinstance(w["huur"], (int, float)) or not 300 <= w["huur"] <= 3000:
        fouten.append(f"{n}: huur klopt niet")
    if not isinstance(w["m2"], (int, float)) or w["m2"] <= 40:
        fouten.append(f"{n}: te klein of geen oppervlakte")
    if w["slaapkamers"] is not None and w["slaapkamers"] < 2:
        fouten.append(f"{n}: minder dan 2 slaapkamers")
    if not TIJD.fullmatch(w["eerst_gezien"]) or not TIJD.fullmatch(w["laatst_gezien"]):
        fouten.append(f"{n}: tijd moet JJJJ-MM-DDTUU:MM zijn")
    if any(w[v] is not None and not TIJD.fullmatch(w[v]) for v in ("sluit", "gecontroleerd")):
        fouten.append(f"{n}: sluit en gecontroleerd moeten JJJJ-MM-DDTUU:MM of null zijn")
    if w["online_sinds"] is not None and not re.fullmatch(r"\d{4}-\d\d-\d\d", w["online_sinds"]):
        fouten.append(f"{n}: online_sinds moet JJJJ-MM-DD of null zijn")
    f = w["factor"]
    if f is not None and not (isinstance(f, list) and len(f) == 2 and all(isinstance(x, (int, float)) for x in f) and 2 <= f[0] <= f[1] <= 6):
        fouten.append(f"{n}: factor moet [laagste, hoogste] of null zijn")
    if (f is None) != (w["factor_bron"] is None) or w["factor_bron"] not in (None, "verhuurder", "gebruikelijk"):
        fouten.append(f"{n}: factor_bron moet verhuurder of gebruikelijk zijn, en null als factor null is")
    if w["tweede_inkomen"] not in (None, 50, 100):
        fouten.append(f"{n}: tweede_inkomen moet 100, 50 of null zijn")
    if w["status"] == "beschikbaar" and f is None and not w["inkomenseis"]:
        fouten.append(f"{n}: vul factor in, zo nodig de gebruikelijke eis van de verhuurder")
    if w["status"] == "beschikbaar" and w["stadsdeel"] == "Zuidoost":
        fouten.append(f"{n}: Zuidoost valt buiten het zoekgebied")
    if w["status"] == "beschikbaar":
        if re.search(r"amsterdam-(110[1-8]|108[67])[a-z]{2}-", w["link"].lower()):
            fouten.append(f"{n}: postcode in de link valt buiten het zoekgebied")
        if re.match(r"(bert-haanstrakade|krijn-taconiskade|pieter-holmplein)-", w["id"]):
            fouten.append(f"{n}: IJburg valt buiten het zoekgebied")
        if re.search(r"corporatie|doorstro|huurders van (ymere|eigen haard|stadgenoot|de key|lieven de key|rochdale|de alliantie)", w["notitie"], re.I):
            fouten.append(f"{n}: voorrang voor doorstromers, hoort niet op de site")
    if w["kans"] == "goed" and w["status"] == "beschikbaar" and (not w["gecontroleerd"] or "funda.nl" in w["link"]):
        fouten.append(f"{n}: goede kans mag alleen na controle op en met een link naar de site van de verhuurder")
open_ = sorted((w for w in woningen if w.get("status") == "beschikbaar" and "rang" in w), key=lambda w: w["rang"])
if [w["rang"] for w in open_] != list(range(1, len(open_) + 1)):
    fouten.append("rang moet voor beschikbare woningen doorlopen van 1 tot en met het aantal")
volgorde = [("goed", "redelijk", "klein").index(w["kans"]) for w in open_ if w.get("kans") in ("goed", "redelijk", "klein")]
if volgorde != sorted(volgorde):
    fouten.append("rang en kans spreken elkaar tegen: goed hoort boven redelijk, redelijk boven klein")
for w in koop:
    n = w.get("id", "?")
    if set(w) != KOOPVELDEN:
        fouten.append(f"{n}: velden wijken af: {set(w) ^ KOOPVELDEN}")
        continue
    if not n.startswith("koop-"):
        fouten.append(f"{n}: id van een koopwoning begint met koop-")
    if w["plaats"] not in KOOPPLAATSEN or w["stadsdeel"] == "Zuidoost":
        fouten.append(f"{n}: buiten het zoekgebied")
    if w["status"] not in ("beschikbaar", "weg") or not str(w["link"]).startswith("https://"):
        fouten.append(f"{n}: status of link klopt niet")
    if not isinstance(w["prijs"], int) or not 100000 <= w["prijs"] <= 1000000 or w["m2"] <= 40 or w["slaapkamers"] < 2:
        fouten.append(f"{n}: prijs, oppervlakte of slaapkamers kloppen niet")
    if any(not TIJD.fullmatch(w[v] or "") for v in ("gecontroleerd", "eerst_gezien", "laatst_gezien")):
        fouten.append(f"{n}: tijd moet JJJJ-MM-DDTUU:MM zijn")
    if w["op_funda"] and not re.fullmatch(r"\d{4}-\d\d-\d\d", w["op_funda"]):
        fouten.append(f"{n}: op_funda moet JJJJ-MM-DD of null zijn")
if sorted(w["rang"] for w in koop if w.get("status") == "beschikbaar") != list(range(1, sum(w.get("status") == "beschikbaar" for w in koop) + 1)):
    fouten.append("rang in koop.json moet doorlopen van 1 tot en met het aantal")
for u in updates:
    if set(u) - {"nagekeken"} != {"tijd", "samenvatting", "nieuw", "weg", "niet_gelukt"} or not TIJD.fullmatch(u["tijd"]):
        fouten.append(f"update {u.get('tijd')}: velden of tijd kloppen niet")
        continue
    for i in u["nieuw"] + u["weg"]:
        if i not in ids:
            fouten.append(f"update {u['tijd']}: onbekende woning {i}")
projecten = json.loads((DATA / "projecten.json").read_text())
for p in projecten:
    if set(p) != {"naam", "huur", "woningen", "stand", "doen", "link"} or not p["link"].startswith("https://"):
        fouten.append(f"project {p.get('naam')}: velden of link kloppen niet")
for bestand in ("woningen.json", "updates.json", "projecten.json", "koop.json"):
    for treffer in PRIVE.finditer((DATA / bestand).read_text()):
        fouten.append(f"{bestand}: mogelijk privégegeven '{treffer.group()}'")

if fouten:
    print("\n".join(fouten))
    sys.exit(1)
print(f"In orde: {len(woningen)} huurwoningen, {len(koop)} koopwoningen, {len(updates)} updates")
