#!/usr/bin/env python3
"""Stuurt na een update een pushmelding naar de iPhone-app, rechtstreeks via Apple.

Gebruik: melding.py --voor <commit>   melding over updates die in die commit nog niet stonden
         melding.py --test            testmelding met de beste huurwoning
         voeg --droog toe om alleen te tonen wat er verstuurd zou worden
"""
import argparse
import json
import os
import pathlib
import subprocess
import sys
import time

WORTEL = pathlib.Path(__file__).resolve().parent.parent


def euro(bedrag):
    return "€ " + f"{bedrag:,.0f}".replace(",", ".")


def lees(naam):
    return json.loads((WORTEL / "data" / f"{naam}.json").read_text())


def nieuwe_updates(voor):
    """Updates die in de vorige versie nog niet stonden."""
    updates = lees("updates")
    oud = subprocess.run(["git", "show", f"{voor}:data/updates.json"], cwd=WORTEL, capture_output=True, text=True)
    if oud.returncode:  # de vorige versie is er niet: neem alleen de laatste update
        return sorted(updates, key=lambda u: u["tijd"])[-1:]
    bekend = {u["tijd"] for u in json.loads(oud.stdout)}
    return [u for u in updates if u["tijd"] not in bekend]


def omschrijf(w):
    prijs = f"{euro(w['huur'])} huur" if "huur" in w else f"{euro(w['prijs'])} koop"
    slk = f", {w['slaapkamers']} slaapkamers" if w["slaapkamers"] else ""
    return f"{prijs}, {w['m2']} m²{slk}"


def maak(updates):
    """Titel, tekst, woning en of er geluid bij hoort."""
    alle = {w["id"]: w for w in lees("woningen") + lees("koop")}
    ids = dict.fromkeys(i for u in updates for i in u["nieuw"])
    nieuw = [alle[i] for i in ids if i in alle and alle[i]["status"] == "beschikbaar"]
    # Huur eerst, want die gaat het snelst weg; daarna op rang.
    nieuw.sort(key=lambda w: ("huur" not in w, w["rang"]))
    if not nieuw:
        weg = len({i for u in updates for i in u["weg"]})
        tekst = "Er zijn geen woningen afgevallen." if not weg else f"{weg} woning{'' if weg == 1 else 'en'} afgevallen."
        return "Geen nieuwe woningen", tekst, None, False
    beste = nieuw[0]
    if all(u.get("nagekeken") for u in updates):  # deze woning is al gemeld door de snelle controle
        kop = f"Nagekeken: {beste['adres']} past" if len(nieuw) == 1 else f"Nagekeken: {len(nieuw)} woningen passen"
        return kop, f"{omschrijf(beste)}. Lees de notitie in de app." if len(nieuw) == 1 else ", ".join(w["adres"] for w in nieuw), beste["id"], True
    if len(nieuw) == 1:
        return f"Nieuw: {beste['adres']}, {beste['plaats']}", omschrijf(beste), beste["id"], True
    return f"{len(nieuw)} nieuwe woningen", f"{beste['adres']}: {omschrijf(beste)}. En nog {len(nieuw) - 1}.", beste["id"], True


def bericht(titel, tekst, woning, geluid):
    aps = {"alert": {"title": titel, "body": tekst}, "interruption-level": "active" if geluid else "passive"}
    if geluid:
        aps["sound"] = "default"
    return {"aps": aps, **({"woning": woning} if woning else {})}


def verstuur(inhoud, sleutel, sleutel_id, team, app, toestellen):
    import httpx
    import jwt

    token = jwt.encode({"iss": team, "iat": int(time.time())}, sleutel, algorithm="ES256", headers={"kid": sleutel_id})
    koppen = {"authorization": f"bearer {token}", "apns-topic": app, "apns-push-type": "alert",
              "apns-priority": "10", "apns-expiration": str(int(time.time()) + 12 * 3600)}
    mislukt = 0
    with httpx.Client(http2=True, timeout=20) as client:
        for nummer, toestel in enumerate(toestellen, 1):
            # Via TestFlight geldt de gewone server, vanuit Xcode de testserver.
            for server in ("api.push.apple.com", "api.sandbox.push.apple.com"):
                r = client.post(f"https://{server}/3/device/{toestel}", json=inhoud, headers=koppen)
                if r.status_code == 200:
                    print(f"Toestel {nummer}: verstuurd")
                    break
                reden = r.json().get("reason", "onbekend") if r.content else "onbekend"
                if reden not in ("BadDeviceToken", "BadEnvironmentKeyInToken"):
                    break
            if r.status_code != 200:
                mislukt += 1
                print(f"Toestel {nummer}: mislukt ({r.status_code}, {reden})")
    return mislukt


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--voor")
    p.add_argument("--test", action="store_true")
    p.add_argument("--droog", action="store_true")
    a = p.parse_args()
    if a.test:
        beste = min((w for w in lees("woningen") if w["status"] == "beschikbaar"), key=lambda w: w["rang"], default=None)
        inhoud = bericht("Testmelding", f"{beste['adres']}: {omschrijf(beste)}" if beste else "De meldingen werken.", beste and beste["id"], True)
    else:
        updates = nieuwe_updates(a.voor or "HEAD~1")
        if not updates:
            print("Geen nieuwe update, dus geen melding.")
            return 0
        inhoud = bericht(*maak(updates))
    print(json.dumps(inhoud, ensure_ascii=False))
    if a.droog:
        return 0
    waarden = {n: os.environ.get(n, "").strip() for n in ("APNS_KEY", "APNS_KEY_ID", "APNS_TEAM_ID", "DEVICE_TOKENS", "BUNDLE_ID")}
    ontbreekt = [n for n, v in waarden.items() if not v]
    if ontbreekt:
        print("Nog niet ingesteld: " + ", ".join(ontbreekt) + ". Er is geen melding verstuurd.")
        return 1 if a.test else 0
    toestellen = [t.strip() for t in waarden["DEVICE_TOKENS"].replace("\n", ",").split(",") if t.strip()]
    return 1 if verstuur(inhoud, waarden["APNS_KEY"], waarden["APNS_KEY_ID"], waarden["APNS_TEAM_ID"], waarden["BUNDLE_ID"], toestellen) else 0


if __name__ == "__main__":
    sys.exit(main())
