(() => {
  const OPSLAG = "woningzoeker-gereageerd";
  const GROEPEN = [
    ["goed", "Goede kans", "Hier eerst reageren."],
    ["redelijk", "Redelijke kans", "Haalbaar, met een kanttekening."],
    ["klein", "Kleine kans", "De inkomenseis is hoog, of anderen gaan voor."],
  ];
  const euro = new Intl.NumberFormat("nl-NL", { style: "currency", currency: "EUR", maximumFractionDigits: 0 });
  const $ = (id) => document.getElementById(id);
  let woningen = [], koop = [], updates = [], projecten = [], filter = "alles";

  const lees = () => { try { return new Set(JSON.parse(localStorage.getItem(OPSLAG)) || []); } catch { return new Set(); } };
  const gereageerd = lees();
  const bewaar = () => { try { localStorage.setItem(OPSLAG, JSON.stringify([...gereageerd])); } catch { /* opslag niet beschikbaar */ } };

  // Tijden in de data zijn Nederlandse tijd zonder zone; toon ze letterlijk.
  const datum = (t) => {
    const [d, u] = t.split("T");
    const dag = new Intl.DateTimeFormat("nl-NL", { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(d + "T00:00:00Z"));
    return u ? `${dag} om ${u.slice(0, 5)}` : dag;
  };

  const dag = (t) => new Intl.DateTimeFormat("nl-NL", { day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(t.slice(0, 10) + "T00:00:00Z"));
  const online = (sinds, gevonden) => `${sinds ? `Online sinds ${dag(sinds)}.` : "Online sinds: niet vermeld."} Gevonden op ${dag(gevonden)}.`;

  const nuTekst = new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Amsterdam", dateStyle: "short", timeStyle: "short" }).format(new Date()).replace(" ", "T");
  const verlopen = (w) => Boolean(w.sluit) && w.sluit < nuTekst;
  const isOpen = (w) => w.status !== "weg" && !verlopen(w);

  // Alles gaat als tekst de pagina in, nooit als HTML.
  const el = (tag, klasse, ...kinderen) => {
    const e = document.createElement(tag);
    if (klasse) e.className = klasse;
    e.append(...kinderen.filter((k) => k !== null && k !== undefined && k !== ""));
    return e;
  };
  const link = (url, tekst, klasse) => {
    if (!/^https:\/\//.test(url || "")) return null;
    const a = el("a", klasse, tekst);
    a.href = url; a.target = "_blank"; a.rel = "noopener noreferrer";
    return a;
  };

  // Inkomen van de gebruiker: alleen in de opslag van deze browser.
  const INKOMEN = "woningzoeker-inkomen";
  const leesInkomen = () => { try { return JSON.parse(localStorage.getItem(INKOMEN)) || {}; } catch { return {}; } };
  let inkomen = leesInkomen();
  const keer = (f) => f.map((x) => x.toLocaleString("nl-NL")).filter((x, i, a) => a.indexOf(x) === i).join(" tot ");
  const bedrag = (n) => euro.format(n).replace(/\s/, "\u00a0");

  // Geeft [soort, kop, uitleg]. Dezelfde regels staan in ios/Woningzoeker/Modellen.swift.
  function toets(w) {
    const eerste = inkomen.eerste || 0, tweede = inkomen.tweede || 0;
    if (!w.factor || eerste + tweede <= 0) return null;
    const [laag, hoog] = w.factor.map((f) => Math.ceil(w.huur * f));
    const spaar = (inkomen.spaar || 0) * 0.1 / 12;
    const oordeel = (telt) => {
      const los = Math.round(eerste + tweede * telt), met = Math.round(eerste + tweede * telt + spaar);
      if (los >= hoog) return ["ja", "Ja, jullie voldoen.", `Jullie hebben ${bedrag(los)} per maand.`];
      if (met >= hoog) return ["ja", "Ja, als jullie spaargeld meetelt.", `Jullie hebben ${bedrag(los)} per maand, met spaargeld ${bedrag(met)}.`];
      if (los >= laag) return ["misschien", `Alleen als ${keer([w.factor[0]])} keer de huur geldt.`, `Jullie hebben ${bedrag(los)} per maand${spaar ? `, met spaargeld ${bedrag(met)}` : ""}.`];
      if (met >= laag) return ["misschien", laag === hoog ? "Ja, als jullie spaargeld meetelt." : `Alleen als ${keer([w.factor[0]])} keer de huur geldt en jullie spaargeld meetelt.`, `Jullie hebben ${bedrag(los)} per maand, met spaargeld ${bedrag(met)}.`];
      return ["nee", "Nee, jullie voldoen niet.", `Jullie hebben ${bedrag(met)} per maand${spaar ? ", met spaargeld erbij" : ""}. Dat is ${bedrag(laag - met)} te weinig.`];
    };
    if (w.tweede_inkomen) return oordeel(w.tweede_inkomen / 100);
    const vol = oordeel(1), half = oordeel(0.5);
    if (tweede > 0 && vol[0] !== "nee" && half[1] !== vol[1]) return [half[0] === "nee" ? "misschien" : vol[0], vol[1], `${vol[2]} Vraag of het tweede inkomen helemaal meetelt.`];
    return vol;
  }

  // De hoogste kale huur die bij dit inkomen past, voor de factor van deze woning.
  function maxHuur(w) {
    const eerste = inkomen.eerste || 0, tweede = inkomen.tweede || 0;
    if (!w.factor || eerste + tweede <= 0) return null;
    const los = Math.round(eerste + tweede * (w.tweede_inkomen ?? 100) / 100);
    const spaar = (inkomen.spaar || 0) * 0.1 / 12, met = Math.round(los + spaar);
    const factoren = [...new Set(w.factor)];
    const per = (som) => factoren.map((f) => bedrag(Math.floor(som / f)) + (factoren.length > 1 ? ` bij ${keer([f])} keer` : "")).join(" en ");
    return el("p", "eis", el("b", "", `Jullie maximale huur${factoren.length > 1 ? "" : ` bij ${keer(factoren)} keer`}: ${per(los)}.`), spaar ? ` Met spaargeld: ${per(met)}.` : "");
  }

  function vraagInkomen() {
    const knop = el("button", "wis", "Vul jullie inkomen in om te zien of jullie voldoen");
    knop.type = "button";
    knop.addEventListener("click", () => {
      $("inkomen").open = true;
      formulier.elements.eerste.focus();
    });
    return knop;
  }

  function huureis(w) {
    if (!w.factor) return w.inkomenseis ? el("p", "eis", `Huureis: ${w.inkomenseis}.`.replaceAll("€ ", "€\u00a0")) : null;
    const bedragen = [...new Set(w.factor.map((f) => bedrag(Math.ceil(w.huur * f))))].join(" tot ");
    const p = el("p", "eis", el("b", "", `Huureis: ${keer(w.factor)} keer de huur.`), ` Dat is ${bedragen} bruto per maand.`);
    if (w.factor_bron === "gebruikelijk") p.append(" De advertentie noemt geen eis, dit is bij deze verhuurder gebruikelijk.");
    const t = toets(w);
    return el("div", "", p, ...(t ? [el("p", "eis", el("b", t[0], t[1]), ` ${t[2]}`), maxHuur(w)] : [vraagInkomen()]));
  }

  const maakBord = (w) => el("div", "bord", el("h3", "", w.adres), el("p", "", w.stadsdeel ? `${w.plaats} ${w.stadsdeel}` : w.plaats));

  function maakActies(w) {
    const vak = document.createElement("input");
    vak.type = "checkbox"; vak.checked = gereageerd.has(w.id);
    vak.addEventListener("change", () => {
      vak.checked ? gereageerd.add(w.id) : gereageerd.delete(w.id);
      bewaar();
      toon();
    });
    return el("div", "acties", link(w.link, "Bekijk de advertentie", "knop"), el("label", "vink", vak, "Gereageerd"));
  }

  function koopKaart(w) {
    const nieuw = updates.length > 1 && updates[0].nieuw.includes(w.id);
    const prijs = el("span", "huur", euro.format(w.prijs), " ", el("small", "", "kosten koper"));
    const feiten = el("p", "feiten", prijs, el("span", "", `${w.m2} m²`), el("span", "", `${w.slaapkamers} slaapkamers`), w.energielabel ? el("span", "", `Energielabel ${w.energielabel}`) : null, nieuw ? el("span", "nieuw", "Nieuw") : null);
    const lasten = [w.vve === 0 ? "Geen VvE." : w.vve == null ? "Bijdrage VvE niet vermeld." : `Bijdrage VvE: ${euro.format(w.vve)} per maand${w.stookkosten == null ? "" : `, plus ${euro.format(w.stookkosten)} stookkosten`}.`];
    lasten.push(`Erfpacht: ${w.erfpacht ? w.erfpacht.charAt(0).toLowerCase() + w.erfpacht.slice(1) : "niet vermeld"}.`);
    const extra = [`Makelaar: ${w.makelaar}.`];
    if (w.bouwjaar) extra.push(`Bouwjaar: ${w.bouwjaar}.`);
    extra.push(online(w.op_funda, w.eerst_gezien));
    return el("article", w.status === "weg" ? "woning weg" : "woning", maakBord(w),
      el("div", "", feiten, el("p", "notitie", w.status === "weg" ? `Afgevallen. ${w.notitie}` : w.notitie), el("p", "notitie", lasten.join(" ").replaceAll("€ ", "€\u00a0")), el("p", "extra", extra.join(" ")), el("p", "extra", `Gecontroleerd op Funda op ${datum(w.gecontroleerd)}.`), maakActies(w)));
  }

  function kaart(w) {
    const nieuw = updates.length > 1 && updates[0].nieuw.includes(w.id);
    const bord = maakBord(w);
    const huur = el("span", "huur", euro.format(w.huur), " ", el("small", "", w.service != null ? `+ ${euro.format(w.service)} service` : "service niet vermeld"));
    const slk = w.slaapkamers == null ? "slaapkamers niet vermeld" : `${w.slaapkamers} slaapkamer${w.slaapkamers === 1 ? "" : "s"}`;
    const feiten = el("p", "feiten", huur, el("span", "", `${w.m2} m²`), el("span", "", slk), el("span", "", w.segment === "middenhuur" ? "Middenhuur" : "Vrije sector"), nieuw ? el("span", "nieuw", "Nieuw") : null);

    const extra = [`Verhuurder: ${w.verhuurder}.`];
    if (w.beschikbaar) extra.push(`Beschikbaar: ${w.beschikbaar.charAt(0).toLowerCase() + w.beschikbaar.slice(1)}.`);
    extra.push(`Reageren via ${w.reageren_via}.`);
    extra.push(online(w.online_sinds, w.eerst_gezien));
    const druk = [];
    if (w.sluit) druk.push(verlopen(w) ? "De reactietijd is voorbij." : `Reageer uiterlijk ${datum(w.sluit)}.`);
    if (w.reacties != null) druk.push(`Al ${w.reacties} aanvragen.`);
    const bron = w.gecontroleerd ? `Gecontroleerd bij de verhuurder op ${datum(w.gecontroleerd)}.` : "Nog niet bij de verhuurder zelf gecontroleerd, alleen op Funda.";

    const acties = maakActies(w);
    return el("article", w.status === "weg" ? "woning weg" : "woning", bord,
      el("div", "", feiten, druk.length ? el("p", "druk", druk.join(" ")) : null, w.status === "weg" ? null : huureis(w), el("p", "notitie", w.status === "weg" ? `Afgevallen. ${w.notitie}` : w.notitie), el("p", "extra", extra.join(" ").replaceAll("€ ", "€\u00a0")), el("p", w.gecontroleerd ? "extra" : "extra let-op", bron), acties));
  }

  function toon() {
    const metVink = filter === "gereageerd";
    const zichtbaar = woningen.filter((w) => metVink ? gereageerd.has(w.id) : isOpen(w) && !gereageerd.has(w.id) && ["alles", "huren"].includes(filter));
    const teKoop = koop.filter((w) => metVink ? gereageerd.has(w.id) : isOpen(w) && !gereageerd.has(w.id) && ["alles", "kopen"].includes(filter)).sort((a, b) => a.rang - b.rang);
    const doel = $("woningen");
    doel.replaceChildren();
    const aantal = [...woningen, ...koop].filter((w) => gereageerd.has(w.id)).length;
    document.querySelector('[data-filter="gereageerd"]').textContent = aantal ? `Gereageerd (${aantal})` : "Gereageerd";
    if (filter === "nieuwbouw") {
      doel.append(el("section", "groep", el("h2", "", "Nieuwbouw en wachtlijsten"),
        el("p", "", "Projecten om nu al bij aan te melden, zodat je bericht krijgt als er iets vrijkomt."),
        ...projecten.map((p) => el("article", "project", el("h3", "", p.naam), el("p", "", `${p.huur}. ${p.woningen}.`), el("p", "", p.stand), el("p", "extra", p.doen), el("div", "acties", link(p.link, "Bekijk het project", "knop"))))));
      return;
    }
    for (const [sleutel, kop, uitleg] of GROEPEN) {
      const lijst = zichtbaar.filter((w) => w.kans === sleutel)
        .sort((a, b) => a.rang - b.rang);
      if (lijst.length) doel.append(el("section", "groep", el("h2", "", `Huren: ${kop.toLowerCase()}`), el("p", "", uitleg), ...lijst.map(kaart)));
    }
    if (teKoop.length) {
      doel.append(el("section", "groep", el("h2", "", "Te koop"), el("p", "", "Bovenaan staan de woningen met de laagste en duidelijkste vaste kosten."), ...teKoop.map(koopKaart)));
    }
    if (!zichtbaar.length && !teKoop.length) {
      doel.append(el("p", "leeg", filter === "gereageerd"
        ? "Vink “Gereageerd” aan bij een woning. Hij verhuist dan naar dit tabblad."
        : "Er staan nu geen nieuwe passende woningen open. De volgende update komt om 08:40 of 16:40."));
    }
  }

  function toonUpdates() {
    const opId = new Map([...woningen, ...koop].map((w) => [w.id, w]));
    const namen = (ids) => el("ul", "", ...ids.map((id) => {
      const w = opId.get(id);
      return el("li", "", w ? (link(w.link, w.adres) || w.adres) : id, w ? (w.status === "weg" ? `: ${w.notitie}` : `, ${euro.format(w.huur ?? w.prijs)}`) : "");
    }));
    $("updates").replaceChildren(...updates.map((u, i) => {
      const inhoud = el("div", "inhoud", el("p", "", u.samenvatting));
      if (u.nieuw.length) inhoud.append(el("p", "", "Nieuw in deze update:"), namen(u.nieuw));
      if (u.weg.length) inhoud.append(el("p", "", "Afgevallen:"), namen(u.weg));
      if (u.niet_gelukt.length) inhoud.append(el("p", "", "Niet kunnen lezen:"), el("ul", "", ...u.niet_gelukt.map((t) => el("li", "", t))));
      const n = u.nieuw.length;
      const d = el("details", "", el("summary", "", `${datum(u.tijd)}: ${n ? `${n} nieuwe woning${n === 1 ? "" : "en"}` : "niets nieuws"}`), inhoud);
      d.open = i === 0;
      return d;
    }));
  }

  document.querySelectorAll("[data-filter]").forEach((knop) => knop.addEventListener("click", () => {
    filter = knop.dataset.filter;
    document.querySelectorAll("[data-filter]").forEach((k) => k.setAttribute("aria-pressed", String(k === knop)));
    toon();
  }));

  const formulier = $("inkomen-form");
  const vulIn = () => { for (const v of ["eerste", "tweede", "spaar"]) formulier.elements[v].value = inkomen[v] || ""; };
  vulIn();
  const bewaarInkomen = () => { try { localStorage.setItem(INKOMEN, JSON.stringify(inkomen)); } catch { /* opslag niet beschikbaar */ } };
  formulier.addEventListener("submit", (e) => e.preventDefault());
  formulier.addEventListener("input", () => {
    inkomen = Object.fromEntries(["eerste", "tweede", "spaar"].map((v) => [v, Math.max(0, formulier.elements[v].valueAsNumber || 0)]));
    bewaarInkomen();
    toon();
  });
  $("wis").addEventListener("click", () => {
    inkomen = {};
    try { localStorage.removeItem(INKOMEN); } catch { /* opslag niet beschikbaar */ }
    vulIn();
    toon();
  });

  const haal = (pad) => fetch(pad, { cache: "no-cache" }).then((r) => { if (!r.ok) throw new Error(pad); return r.json(); });
  Promise.all([haal("data/woningen.json"), haal("data/updates.json"), haal("data/projecten.json"), haal("data/koop.json")]).then(([w, u, p, k]) => {
    woningen = w;
    koop = k;
    projecten = p;
    updates = u.sort((a, b) => b.tijd.localeCompare(a.tijd));
    const tel = (lijst, een, meer) => { const n = lijst.filter(isOpen).length; return `${n} ${n === 1 ? een : meer}`; };
    $("titel").textContent = `${tel(woningen, "huurwoning", "huurwoningen")} en ${tel(koop, "koopwoning", "koopwoningen")}`;
    if (updates[0]) {
      $("advies").textContent = updates[0].samenvatting;
      $("bijgewerkt").textContent = `Bijgewerkt op ${datum(updates[0].tijd)}`;
    }
    toon();
    toonUpdates();
  }).catch(() => {
    $("woningen").replaceChildren(el("p", "leeg", "De woningen konden niet worden geladen. Ververs de pagina om het opnieuw te proberen."));
  });
})();
