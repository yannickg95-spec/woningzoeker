(() => {
  const OPSLAG = "woningzoeker-gereageerd";
  const SNEL = "https://raw.githubusercontent.com/yannickg95-spec/woningzoeker/snel/snel.json";
  const GROEPEN = [
    ["gevonden", "Nog niet nagekeken", "Automatisch gevonden bij de verhuurder en nog niet nagekeken. Lees zelf de voorwaarden."],
    ["goed", "Goede kans", "Hier eerst reageren."],
    ["redelijk", "Redelijke kans", "Haalbaar, met een kanttekening."],
    ["klein", "Kleine kans", "De inkomenseis is hoog, of anderen gaan voor."],
  ];
  const euro = new Intl.NumberFormat("nl-NL", { style: "currency", currency: "EUR", maximumFractionDigits: 0 });
  const $ = (id) => document.getElementById(id);
  let woningen = [], koop = [], updates = [], projecten = [], vondsten = [], filter = "alles";

  // Per woning hoe het ermee staat. Eerder werden alleen id's bewaard, zonder stand.
  const STANDEN = ["gereageerd", "uitgenodigd", "bezichtigd", "afgewezen"];
  const lees = () => { try { return new Map((JSON.parse(localStorage.getItem(OPSLAG)) || []).map((x) => Array.isArray(x) ? x : [x, "gereageerd"])); } catch { return new Map(); } };
  const gereageerd = lees();
  const bewaar = () => { try { localStorage.setItem(OPSLAG, JSON.stringify([...gereageerd])); } catch { /* opslag niet beschikbaar */ } };

  // Tijden in de data zijn Nederlandse tijd zonder zone; toon ze letterlijk.
  const datum = (t) => {
    const [d, u] = t.split("T");
    const dag = new Intl.DateTimeFormat("nl-NL", { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(d + "T00:00:00Z"));
    return u ? `${dag} om ${u.slice(0, 5)}` : dag;
  };

  const dag = (t) => new Intl.DateTimeFormat("nl-NL", { day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(t.slice(0, 10) + "T00:00:00Z"));
  const online = (sinds, gevonden) => `${sinds ? `Online sinds ${dag(sinds)}.` : "Online sinds: niet vermeld."} Gevonden op ${datum(gevonden)}.`;

  // Hoe lang een woning al beschikbaar is. Dezelfde regels staan in ios/Woningzoeker/Modellen.swift.
  const minuten = (t) => Math.max(0, Math.round((Date.parse(nuTekst + "Z") - Date.parse(t + "Z")) / 60000));
  function leeftijd(w) {
    const sinds = "prijs" in w ? w.op_funda : w.online_sinds, gevonden = w.eerst_gezien, weer = w.weer_open;
    const moment = weer || (sinds && sinds < gevonden.slice(0, 10) ? sinds : gevonden);
    const dagen = Math.max(0, Math.round((Date.parse(nuTekst.slice(0, 10)) - Date.parse(moment.slice(0, 10))) / 86400000));
    const aantal = dagen === 1 ? "1 dag" : `${dagen} dagen`, m = minuten(weer || gevonden);
    const geleden = m < 2 ? "zojuist" : m < 60 ? `${m} minuten geleden` : m < 1440 ? `${Math.floor(m / 60)} uur geleden` : null;
    let tekst;
    if (weer) tekst = `Weer te huur, ${geleden || `${aantal} geleden`}`;
    else if (sinds) tekst = (dagen === 0 ? "Vandaag online gekomen" : dagen === 1 ? "Gisteren online gekomen" : `${aantal} online`) + (geleden ? `, ${geleden} gevonden` : "");
    else tekst = geleden ? `${geleden.charAt(0).toUpperCase() + geleden.slice(1)} gevonden` : `Minstens ${aantal} online`;
    return { moment, tekst, vers: dagen <= 1, groep: dagen <= 1 ? "vandaag en gisteren" : dagen <= 7 ? "deze week" : "langer dan een week" };
  }
  const opNieuwste = (a, b) => leeftijd(b).moment.localeCompare(leeftijd(a).moment) || a.rang - b.rang;
  const leeftijdTekst = (w) => { if (!isOpen(w)) return null; const l = leeftijd(w); return el("p", l.vers ? "leeftijd vers" : "leeftijd", l.tekst); };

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
      vak.checked ? gereageerd.set(w.id, "gereageerd") : gereageerd.delete(w.id);
      bewaar();
      toon();
    });
    const acties = el("div", "acties", link(w.link, "Bekijk de advertentie", "knop"), el("label", "vink", vak, "Gereageerd"));
    const stand = gereageerd.get(w.id);
    if (!stand) return acties;
    const zet = (nieuw) => { gereageerd.set(w.id, nieuw); bewaar(); toon(); };
    const nee = document.createElement("input");
    nee.type = "checkbox"; nee.checked = stand === "afgewezen";
    nee.addEventListener("change", () => zet(nee.checked ? "afgewezen" : "gereageerd"));
    acties.append(el("label", "vink", nee, "Afgewezen"));
    if (stand !== "afgewezen") {
      const keuze = el("select", "", ...STANDEN.slice(0, 3).map((s) => new Option(s.charAt(0).toUpperCase() + s.slice(1), s, false, s === stand)));
      keuze.addEventListener("change", () => zet(keuze.value));
      acties.append(el("label", "stand", "Stand", keuze));
    }
    return acties;
  }

  // Filters en maandlasten voor koopwoningen, alleen in deze browser bewaard.
  const KOOPFILTER = "woningzoeker-koopfilter";
  const koopForm = $("koopfilter-form");
  const waarde = (naam) => koopForm.elements[naam].value;
  const cijfer = (naam) => { const n = koopForm.elements[naam].valueAsNumber; return Number.isFinite(n) ? n : null; };
  const isHuis = (w) => w.vve === 0;
  const isKlus = (w) => w.notitie.startsWith("Kluswoning");

  function hypotheek(w) {
    const lening = Math.max(0, w.prijs - (cijfer("eigen") ?? 0)), r = (cijfer("rente") ?? 0) / 1200;
    return r > 0 ? lening * r / (1 - (1 + r) ** -360) : lening / 360;
  }
  const maandlast = (w) => hypotheek(w) + (w.vve ?? 0);

  function past(w) {
    const pacht = (w.erfpacht || "").toLowerCase(), eigen = pacht.includes("eigen grond");
    const label = waarde("label"), max = cijfer("prijs"), vve = cijfer("vve"), m2 = cijfer("m2");
    return (!waarde("plaats") || w.plaats === waarde("plaats"))
      && (max === null || w.prijs <= max)
      && (vve === null || (w.vve !== null && w.vve <= vve))
      && (m2 === null || w.m2 >= m2)
      && w.slaapkamers >= Number(waarde("slaapkamers"))
      && (!waarde("soort") || isHuis(w) === (waarde("soort") === "huis"))
      && (!waarde("klus") || isKlus(w) === (waarde("klus") === "alleen"))
      && (!waarde("grond") || eigen || (waarde("grond") === "vrij" && pacht.includes("afgekocht")))
      && (!label || (Boolean(w.energielabel) && w.energielabel[0] <= label));
  }

  const VOLGORDE = {
    kosten: (a, b) => a.rang - b.rang,
    nieuwste: opNieuwste,
    prijs: (a, b) => a.prijs - b.prijs || a.rang - b.rang,
    meter: (a, b) => a.prijs / a.m2 - b.prijs / b.m2,
    grootste: (a, b) => b.m2 - a.m2 || a.rang - b.rang,
    maandlast: (a, b) => maandlast(a) - maandlast(b),
  };

  function vulPlaatsen() {
    const tel = new Map();
    koop.filter(isOpen).forEach((w) => tel.set(w.plaats, (tel.get(w.plaats) || 0) + 1));
    const keuze = koopForm.elements.plaats;
    keuze.append(...[...tel].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])).map(([naam, n]) => new Option(`${naam} (${n})`, naam)));
    try { for (const [naam, v] of Object.entries(JSON.parse(localStorage.getItem(KOOPFILTER)) || {})) if (koopForm.elements[naam]) koopForm.elements[naam].value = v; } catch { /* opslag niet beschikbaar */ }
    if (keuze.selectedIndex < 0) keuze.value = ""; // de bewaarde plaats heeft geen woningen meer
  }
  const bewaarFilter = () => { try { localStorage.setItem(KOOPFILTER, JSON.stringify(Object.fromEntries(new FormData(koopForm)))); } catch { /* opslag niet beschikbaar */ } };
  koopForm.addEventListener("submit", (e) => e.preventDefault());
  koopForm.addEventListener("input", () => { bewaarFilter(); toon(); });
  $("wis-filter").addEventListener("click", () => {
    const { rente, eigen, volgorde } = Object.fromEntries(new FormData(koopForm));
    koopForm.reset();
    Object.entries({ rente, eigen, volgorde }).forEach(([naam, v]) => { koopForm.elements[naam].value = v; });
    bewaarFilter();
    toon();
  });

  function koopKaart(w) {
    const nieuw = isOpen(w) && leeftijd(w).vers;
    const prijs = el("span", "huur", euro.format(w.prijs), " ", el("small", "", "kosten koper"));
    const feiten = el("p", "feiten", prijs, el("span", "", `${w.m2} m²`), el("span", "", `${w.slaapkamers} slaapkamers`), w.energielabel ? el("span", "", `Energielabel ${w.energielabel}`) : null, nieuw ? el("span", "nieuw", "Nieuw") : null);
    const lasten = [w.vve === 0 ? "Geen VvE." : w.vve == null ? "Bijdrage VvE niet vermeld." : `Bijdrage VvE: ${euro.format(w.vve)} per maand${w.stookkosten == null ? "" : `, plus ${euro.format(w.stookkosten)} stookkosten`}.`];
    lasten.push(`Erfpacht: ${w.erfpacht ? w.erfpacht.charAt(0).toLowerCase() + w.erfpacht.slice(1) : "niet vermeld"}.`);
    const extra = [`Makelaar: ${w.makelaar}.`];
    if (w.bouwjaar) extra.push(`Bouwjaar: ${w.bouwjaar}.`);
    extra.push(online(w.op_funda, w.eerst_gezien));
    return el("article", w.status === "weg" ? "woning weg" : "woning", maakBord(w),
      el("div", "", leeftijdTekst(w), feiten, el("p", "notitie", w.status === "weg" ? `Afgevallen. ${w.notitie}` : w.notitie), el("p", "notitie", lasten.join(" ").replaceAll("€ ", "€\u00a0")), el("p", "extra", `Geschat ${bedrag(maandlast(w))} bruto per maand: hypotheek bij ${(cijfer("rente") ?? 0).toLocaleString("nl-NL")}% rente, ${w.vve === null ? "nog zonder VvE" : isHuis(w) ? "zonder onderhoud" : "met VvE"}.`), el("p", "extra", extra.join(" ")), el("p", "extra", `Gecontroleerd op Funda op ${datum(w.gecontroleerd)}.`), maakActies(w)));
  }

  function kaart(w) {
    const nieuw = isOpen(w) && leeftijd(w).vers;
    const bord = maakBord(w);
    const huur = el("span", "huur", euro.format(w.huur), " ", el("small", "", w.service != null ? `+ ${euro.format(w.service)} service` : "service niet vermeld"));
    const slk = w.slaapkamers == null ? "slaapkamers niet vermeld" : `${w.slaapkamers} slaapkamer${w.slaapkamers === 1 ? "" : "s"}`;
    const feiten = el("p", "feiten", huur, el("span", "", `${w.m2} m²`), el("span", "", slk), w.segment ? el("span", "", w.segment === "middenhuur" ? "Middenhuur" : "Vrije sector") : null, isOpen(w) ? el("span", "", (GROEPEN.find((g) => g[0] === w.kans) || [])[1]) : null, nieuw ? el("span", "nieuw", "Nieuw") : null);

    const extra = [`Verhuurder: ${w.verhuurder}.`];
    if (w.beschikbaar) extra.push(`Beschikbaar: ${w.beschikbaar.charAt(0).toLowerCase() + w.beschikbaar.slice(1)}.`);
    extra.push(`Reageren via ${w.reageren_via}.`);
    extra.push(online(w.online_sinds, w.eerst_gezien));
    const druk = [];
    if (w.sluit) druk.push(verlopen(w) ? "De reactietijd is voorbij." : `Reageer uiterlijk ${datum(w.sluit)}.`);
    if (w.reacties != null) druk.push(`Al ${w.reacties} aanvragen.`);
    const bron = w.kans === "gevonden" ? null : w.gecontroleerd ? `Gecontroleerd bij de verhuurder op ${datum(w.gecontroleerd)}.` : "Nog niet bij de verhuurder zelf gecontroleerd, alleen op Funda.";

    const acties = maakActies(w);
    return el("article", w.status === "weg" ? "woning weg" : "woning", bord,
      el("div", "", leeftijdTekst(w), feiten, druk.length ? el("p", "druk", druk.join(" ")) : null, w.status === "weg" ? null : huureis(w), el("p", "notitie", w.status === "weg" ? `Afgevallen. ${w.notitie}` : w.notitie), el("p", "extra", extra.join(" ").replaceAll("€ ", "€\u00a0")), bron && el("p", w.gecontroleerd ? "extra" : "extra let-op", bron), acties));
  }

  // Woningen uit de snelle controle die nog niet op de lijst staan. Zelfde regels als in Modellen.swift en Winkel.swift.
  function maakVondsten(snel) {
    const bekend = new Set(woningen.filter(isOpen).map((w) => w.id));
    return snel.woningen.filter((w, i, alle) => w.status === "open" && !w.op_site && !w.afgekeurd && !bekend.has(w.id) && alle.findIndex((x) => x.id === w.id) === i)
      .map((w) => ({
        ...w, kans: "gevonden", rang: 0, stadsdeel: null, service: null, segment: null, inkomenseis: null, beschikbaar: null, gecontroleerd: null, status: "beschikbaar",
        reageren_via: w.verhuurder === "MVGM Wonen" ? "ikwilhuren.nu" : `de site van ${w.verhuurder}`, notitie: w.let_op || "",
      }))
      .filter(isOpen)
      .sort((a, b) => (b.online_sinds || b.eerst_gezien).localeCompare(a.online_sinds || a.eerst_gezien));
  }

  // Zag de snelle controle na de laatste update dat een woning weg is, dan valt hij meteen af.
  function verwerkStatus(snel) {
    const gezien = new Map(snel.woningen.map((w) => [w.id, w]));
    return woningen.map((w) => {
      const nu = gezien.get(w.id);
      if (nu) w = { ...w, weer_open: nu.weer_open };
      if (!isOpen(w) || !nu || nu.status === "open" || !((snel.bronnen[nu.verhuurder]?.gelezen || "") > (w.gecontroleerd || ""))) return w;
      return { ...w, status: "weg", notitie: `Status bij ${nu.verhuurder}: ${(nu.stand || "niet meer beschikbaar").toLowerCase()}.` };
    });
  }

  // Huurwoningen met een te hoge huureis komen nergens in beeld. Zonder ingevuld inkomen is dat bij een net gevonden woning niet te zeggen.
  const mag = (w) => { const t = toets(w); return t ? t[0] !== "nee" : w.kans !== "gevonden"; };

  function toon() {
    const tel = (n, een, meer) => `${n} ${n === 1 ? een : meer}`;
    $("titel").textContent = `${tel(woningen.filter((w) => isOpen(w) && mag(w)).length, "huurwoning", "huurwoningen")} en ${tel(koop.filter(isOpen).length, "koopwoning", "koopwoningen")}`;
    const metVink = filter === "gereageerd";
    const bekend = new Set(woningen.map((w) => w.id));
    const huur = [...vondsten.filter((w) => !metVink || !bekend.has(w.id)), ...woningen];
    const zichtbaar = huur.filter((w) => metVink ? gereageerd.has(w.id) : isOpen(w) && !gereageerd.has(w.id) && ["alles", "huren"].includes(filter) && mag(w));
    const openKoop = koop.filter((w) => isOpen(w) && !gereageerd.has(w.id));
    const teKoop = metVink ? koop.filter((w) => gereageerd.has(w.id)).sort((a, b) => a.rang - b.rang)
      : ["alles", "kopen"].includes(filter) ? openKoop.filter(past).sort(VOLGORDE[waarde("volgorde")] || VOLGORDE.kosten) : [];
    $("koopfilter").hidden = filter !== "kopen";
    $("huurvolgorde").parentElement.hidden = !["alles", "huren"].includes(filter);
    $("koopfilter-kop").textContent = `Filter en sorteer: ${openKoop.filter(past).length} van ${openKoop.length}`;
    const doel = $("woningen");
    doel.replaceChildren();
    const aantal = [...huur, ...koop].filter((w, i, alle) => alle.findIndex((x) => x.id === w.id) === i).filter((w) => gereageerd.has(w.id)).length;
    document.querySelector('[data-filter="gereageerd"]').textContent = aantal ? `Gereageerd (${aantal})` : "Gereageerd";
    if (filter === "nieuwbouw") {
      doel.append(el("section", "groep", el("h2", "", "Nieuwbouw en wachtlijsten"),
        el("p", "", "Projecten om nu al bij aan te melden, zodat je bericht krijgt als er iets vrijkomt."),
        ...projecten.map((p) => el("article", "project", el("h3", "", p.naam), el("p", "", `${p.huur}. ${p.woningen}.`), el("p", "", p.stand), el("p", "extra", p.doen), el("div", "acties", link(p.link, "Bekijk het project", "knop"))))));
      return;
    }
    if (metVink) {
      const alles = [...zichtbaar, ...teKoop];
      const mvgm = zichtbaar.filter((w) => w.reageren_via === "ikwilhuren.nu" && isOpen(w) && gereageerd.get(w.id) !== "afgewezen").length;
      for (const stand of ["uitgenodigd", "bezichtigd", "gereageerd", "afgewezen"]) {
        const lijst = alles.filter((w) => gereageerd.get(w.id) === stand).sort((a, b) => isOpen(b) - isOpen(a));
        if (!lijst.length) continue;
        const uitleg = stand === "gereageerd" && mvgm ? `MVGM staat 5 aanvragen tegelijk toe. Je hebt er ${mvgm} openstaan.` : null;
        doel.append(el("section", "groep", el("h2", "", stand.charAt(0).toUpperCase() + stand.slice(1)), uitleg && el("p", "", uitleg), ...lijst.map((w) => "prijs" in w ? koopKaart(w) : kaart(w))));
      }
      if (!alles.length) doel.append(el("p", "leeg", "Vink “Gereageerd” aan bij een woning. Hij verhuist dan naar dit tabblad."));
      return;
    }
    // Woningen op volgorde van nieuwste, met een kop per periode.
    const perPeriode = (soort, lijst, maak) => {
      const groepen = new Map();
      for (const w of lijst) { const g = leeftijd(w).groep; groepen.set(g, [...(groepen.get(g) || []), maak(w)]); }
      for (const [naam, kaarten] of groepen) doel.append(el("section", "groep", el("h2", "", `${soort}: ${naam}`), ...kaarten));
    };
    const opNieuw = $("huurvolgorde").value === "nieuwste";
    if (opNieuw) perPeriode("Huren", [...zichtbaar].sort(opNieuwste), kaart);
    else for (const [sleutel, kop, uitleg] of GROEPEN) {
      const lijst = zichtbaar.filter((w) => w.kans === sleutel)
        .sort((a, b) => a.rang - b.rang);
      if (lijst.length) doel.append(el("section", "groep", el("h2", "", `Huren: ${kop.toLowerCase()}`), el("p", "", uitleg), ...lijst.map(kaart)));
    }
    if (waarde("volgorde") === "nieuwste") perPeriode("Kopen", teKoop, koopKaart);
    else if (teKoop.length) {
      doel.append(el("section", "groep", el("h2", "", "Te koop"), waarde("volgorde") === "kosten" ? el("p", "", "Bovenaan staan de woningen met de laagste en duidelijkste vaste kosten.") : null, ...teKoop.map(koopKaart)));
    }
    if (!zichtbaar.length && !teKoop.length) {
      doel.append(el("p", "leeg", filter === "kopen" && openKoop.length
        ? "Geen koopwoning past bij je filters."
        : "Er staan nu geen nieuwe passende woningen open. Nieuwe huurwoningen verschijnen hier vanzelf; de volgende grote update komt om 08:40."));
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

  const HUURVOLGORDE = "woningzoeker-huurvolgorde";
  try { if (localStorage.getItem(HUURVOLGORDE) === "kans") $("huurvolgorde").value = "kans"; } catch { /* opslag niet beschikbaar */ }
  $("huurvolgorde").addEventListener("change", (e) => {
    try { localStorage.setItem(HUURVOLGORDE, e.target.value); } catch { /* opslag niet beschikbaar */ }
    toon();
  });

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
    if (updates[0]) {
      $("advies").textContent = updates[0].samenvatting;
      $("bijgewerkt").textContent = `Bijgewerkt op ${datum(updates[0].tijd)}`;
    }
    vulPlaatsen();
    toon();
    toonUpdates();
    // De snelle controle is een extra: lukt die niet, dan blijft de rest van de pagina gewoon werken.
    haal(SNEL).then((snel) => {
      woningen = verwerkStatus(snel);
      vondsten = maakVondsten(snel);
      $("snel").textContent = `Snelle controle bij verhuurders: ${datum(snel.tijd)}`;
      toon();
    }).catch(() => {});
  }).catch(() => {
    $("woningen").replaceChildren(el("p", "leeg", "De woningen konden niet worden geladen. Ververs de pagina om het opnieuw te proberen."));
  });
})();
