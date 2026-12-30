#!/usr/bin/env python3
"""Controleert de data voordat er gepusht wordt. Stopt met foutcode 1 bij een probleem."""
import json
import pathlib
import re
import sys

DATA = pathlib.Path(__file__).resolve().parent.parent / "data"
VELDEN = {"id", "adres", "stadsdeel", "huur", "service", "m2", "slaapkamers", "segment", "kans", "rang", "inkomenseis",
          "verhuurder", "reageren_via", "link", "beschikbaar", "sluit", "reacties", "gecontroleerd", "notitie", "status",
          "eerst_gezien", "laatst_gezien"}
TIJD = re.compile(r"\d{4}-\d\d-\d\dT\d\d:\d\d")
# De site is openbaar: deze woorden horen er nooit in te staan.
PRIVE = re.compile(r"spaargeld|jullie inkomen|jouw inkomen|zzp|loondienst|jaarloon|\bwinst\b|\bbsn\b|@", re.I)

fouten = []
woningen = json.loads((DATA / "woningen.json").read_text())
updates = json.loads((DATA / "updates.json").read_text())

ids = [w.get("id") for w in woningen]
if len(ids) != len(set(ids)):
    fouten.append("dubbele id in woningen.json")
for w in woningen:
    n = w.get("id", "?")
    if set(w) != VELDEN:
        fouten.append(f"{n}: velden wijken af: {set(w) ^ VELDEN}")
        continue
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
for u in updates:
    if set(u) != {"tijd", "samenvatting", "nieuw", "weg", "niet_gelukt"} or not TIJD.fullmatch(u["tijd"]):
        fouten.append(f"update {u.get('tijd')}: velden of tijd kloppen niet")
        continue
    for i in u["nieuw"] + u["weg"]:
        if i not in ids:
            fouten.append(f"update {u['tijd']}: onbekende woning {i}")
projecten = json.loads((DATA / "projecten.json").read_text())
for p in projecten:
    if set(p) != {"naam", "huur", "woningen", "stand", "doen", "link"} or not p["link"].startswith("https://"):
        fouten.append(f"project {p.get('naam')}: velden of link kloppen niet")
for bestand in ("woningen.json", "updates.json", "projecten.json"):
    for treffer in PRIVE.finditer((DATA / bestand).read_text()):
        fouten.append(f"{bestand}: mogelijk privégegeven '{treffer.group()}'")

if fouten:
    print("\n".join(fouten))
    sys.exit(1)
print(f"In orde: {len(woningen)} woningen, {len(updates)} updates")
