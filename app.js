(() => {
  const OPSLAG = "woningzoeker-gereageerd";
  const GROEPEN = [
    ["goed", "Goede kans", "Hier eerst reageren."],
    ["redelijk", "Redelijke kans", "Haalbaar, met een kanttekening."],
    ["klein", "Kleine kans", "De inkomenseis is hoog, of anderen gaan voor."],
  ];
  const euro = new Intl.NumberFormat("nl-NL", { style: "currency", currency: "EUR", maximumFractionDigits: 0 });
  const $ = (id) => document.getElementById(id);
  let woningen = [], updates = [], projecten = [], filter = "alles";

  const lees = () => { try { return new Set(JSON.parse(localStorage.getItem(OPSLAG)) || []); } catch { return new Set(); } };
  const gereageerd = lees();
  const bewaar = () => { try { localStorage.setItem(OPSLAG, JSON.stringify([...gereageerd])); } catch { /* opslag niet beschikbaar */ } };

  // Tijden in de data zijn Nederlandse tijd zonder zone; toon ze letterlijk.
  const datum = (t) => {
    const [d, u] = t.split("T");
    const dag = new Intl.DateTimeFormat("nl-NL", { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(d + "T00:00:00Z"));
    return u ? `${dag} om ${u.slice(0, 5)}` : dag;
  };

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

  function kaart(w) {
    const nieuw = updates.length > 1 && updates[0].nieuw.includes(w.id);
    const bord = el("div", "bord", el("h3", "", w.adres), el("p", "", w.stadsdeel ? `Amsterdam ${w.stadsdeel}` : "Amsterdam"));
    const huur = el("span", "huur", euro.format(w.huur), " ", el("small", "", w.service != null ? `+ ${euro.format(w.service)} service` : "service niet vermeld"));
    const slk = w.slaapkamers == null ? "slaapkamers niet vermeld" : `${w.slaapkamers} slaapkamer${w.slaapkamers === 1 ? "" : "s"}`;
    const feiten = el("p", "feiten", huur, el("span", "", `${w.m2} m²`), el("span", "", slk), el("span", "", w.segment === "middenhuur" ? "Middenhuur" : "Vrije sector"), nieuw ? el("span", "nieuw", "Nieuw") : null);

    const extra = [`Verhuurder: ${w.verhuurder}.`];
    if (w.inkomenseis) extra.push(`Inkomenseis: ${w.inkomenseis}.`);
    if (w.beschikbaar) extra.push(`Beschikbaar: ${w.beschikbaar.charAt(0).toLowerCase() + w.beschikbaar.slice(1)}.`);
    extra.push(`Reageren via ${w.reageren_via}.`);
    const druk = [];
    if (w.sluit) druk.push(verlopen(w) ? "De reactietijd is voorbij." : `Reageer uiterlijk ${datum(w.sluit)}.`);
    if (w.reacties != null) druk.push(`Al ${w.reacties} aanvragen.`);
    const bron = w.gecontroleerd ? `Gecontroleerd bij de verhuurder op ${datum(w.gecontroleerd)}.` : "Nog niet bij de verhuurder zelf gecontroleerd, alleen op Funda.";

    const vak = document.createElement("input");
    vak.type = "checkbox"; vak.checked = gereageerd.has(w.id);
    vak.addEventListener("change", () => {
      vak.checked ? gereageerd.add(w.id) : gereageerd.delete(w.id);
      bewaar();
      if (filter === "gereageerd") toon();
    });
    const acties = el("div", "acties", link(w.link, "Bekijk de advertentie", "knop"), el("label", "vink", vak, "Gereageerd"));
    return el("article", w.status === "weg" ? "woning weg" : "woning", bord,
      el("div", "", feiten, druk.length ? el("p", "druk", druk.join(" ")) : null, el("p", "notitie", w.status === "weg" ? `Afgevallen. ${w.notitie}` : w.notitie), el("p", "extra", extra.join(" ").replaceAll("€ ", "€\u00a0")), el("p", w.gecontroleerd ? "extra" : "extra let-op", bron), acties));
  }

  function toon() {
    const zichtbaar = woningen.filter((w) =>
      filter === "gereageerd" ? gereageerd.has(w.id) : isOpen(w) && (filter === "alles" || w.segment === filter));
    const doel = $("woningen");
    doel.replaceChildren();
    if (filter === "nieuwbouw") {
      doel.append(el("section", "groep", el("h2", "", "Nieuwbouw en wachtlijsten"),
        el("p", "", "Projecten om nu al bij aan te melden, zodat je bericht krijgt als er iets vrijkomt."),
        ...projecten.map((p) => el("article", "project", el("h3", "", p.naam), el("p", "", `${p.huur}. ${p.woningen}.`), el("p", "", p.stand), el("p", "extra", p.doen), el("div", "acties", link(p.link, "Bekijk het project", "knop"))))));
      return;
    }
    for (const [sleutel, kop, uitleg] of GROEPEN) {
      const lijst = zichtbaar.filter((w) => w.kans === sleutel)
        .sort((a, b) => a.rang - b.rang);
      if (lijst.length) doel.append(el("section", "groep", el("h2", "", kop), el("p", "", uitleg), ...lijst.map(kaart)));
    }
    if (!zichtbaar.length) {
      doel.append(el("p", "leeg", filter === "gereageerd"
        ? "Je hebt nog geen woning afgevinkt. Vink “Gereageerd” aan bij een woning om hem hier terug te zien."
        : "Er staan nu geen passende woningen open. De volgende update komt om 08:40 of 16:40."));
    }
  }

  function toonUpdates() {
    const opId = new Map(woningen.map((w) => [w.id, w]));
    const namen = (ids) => el("ul", "", ...ids.map((id) => {
      const w = opId.get(id);
      return el("li", "", w ? (link(w.link, w.adres) || w.adres) : id, w ? (w.status === "weg" ? `: ${w.notitie}` : `, ${euro.format(w.huur)}`) : "");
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

  const haal = (pad) => fetch(pad, { cache: "no-cache" }).then((r) => { if (!r.ok) throw new Error(pad); return r.json(); });
  Promise.all([haal("data/woningen.json"), haal("data/updates.json"), haal("data/projecten.json")]).then(([w, u, p]) => {
    woningen = w;
    projecten = p;
    updates = u.sort((a, b) => b.tijd.localeCompare(a.tijd));
    const open = woningen.filter(isOpen).length;
    $("titel").textContent = `${open} huurwoning${open === 1 ? "" : "en"} in Amsterdam ${open === 1 ? "staat" : "staan"} open`;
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
