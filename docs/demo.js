/* Démo QlikView CI/CD. Le calcul reprend 01_primes.qvs et les règles 01_controle_primes.qvs. */
(function () {
  const D = window.DEMO, S = window.Socle, $ = (s) => document.querySelector(s);
  const el = (tag, texte, attrs = {}) => { const n = document.createElement(tag); if (texte != null) n.textContent = texte; Object.entries(attrs).forEach(([k, v]) => n.setAttribute(k, v)); return n; };
  const L = (p) => S.t(p[0], p[1]);
  const ENVS = ["DEV", "UAT", "PPROD", "PROD"];
  const NOMS = { DEV: ["Développement", "Development"], UAT: ["Recette", "Acceptance"], PPROD: ["Préproduction", "Pre-production"], PROD: ["Production", "Production"] };
  const icone = (ok) => {
    const s = document.createElementNS("http://www.w3.org/2000/svg", "svg"), p = document.createElementNS(s.namespaceURI, "path");
    s.setAttribute("viewBox", "0 0 24 24"); s.setAttribute("aria-hidden", "true");
    p.setAttribute("d", ok ? "M4 13l5 5L20 6" : "M6 6l12 12M18 6L6 18"); s.append(p); return s;
  };

  /* ---------- Anomalies proposées ---------- */
  const change = (id, modif) => (lignes) => lignes.map((p) => (p.ID_Prime === id ? { ...p, ...modif, touche: Object.keys(modif) } : p));
  const CAS = {
    aucune: { nom: ["Rien, les données sont correctes", "Nothing, the data is correct"], modif: (l) => l,
      texte: ["Les six contrôles passent. La version avance d'un environnement à l'autre jusqu'en production.", "All six checks pass. The version moves from one environment to the next, up to production."] },
    periode: { nom: ["Une couverture commence un mois trop tôt", "One cover starts a month too early"], modif: change("P003", { Debut_Couverture: "01/06/2026" }),
      texte: ["Le format est bon, les dates sont valides, rien n'est en double. Seule la comparaison avec le total de référence voit que le montant est faux.", "The format is right, the dates are valid, nothing is duplicated. Only the comparison with the reference total sees that the amount is wrong."] },
    doublon: { nom: ["Une prime arrive en double", "One premium arrives twice"], modif: (l) => l.flatMap((p) => (p.ID_Prime === "P001" ? [p, { ...p, touche: ["ID_Prime"] }] : [p])),
      texte: ["Une ligne de trop, un identifiant répété et un total gonflé : trois contrôles réagissent.", "One row too many, a repeated identifier and an inflated total: three checks react."] },
    negatif: { nom: ["Un montant devient négatif", "One amount turns negative"], modif: change("P006", { Montant_Prime: "-240" }),
      texte: ["Le montant négatif est refusé, et le total ne correspond plus à la référence.", "The negative amount is rejected, and the total no longer matches the reference."] },
    emission: { nom: ["Une prime émise n'a pas de date d'émission", "An issued premium has no issue date"], modif: change("P001", { Date_Emission: "" }),
      texte: ["La date manque. Le total acquis ne bouge pas, mais les primes émises sont faussées : l'erreur serait passée inaperçue sur ce seul indicateur.", "The date is missing. The earned total does not move, but issued premiums are wrong: the error would have gone unnoticed on this figure alone."] },
  };

  /* ---------- Calcul des primes, en centimes ---------- */
  const jour = (t) => { const m = /^(\d\d)\/(\d\d)\/(\d{4})$/.exec(t); return m ? Date.UTC(+m[3], m[2] - 1, +m[1]) / 864e5 : null; };
  const ARRETE = jour("30/06/2026");
  function calculer(lignes) {
    return lignes.map((p) => {
      const deb = jour(p.Debut_Couverture), fin = jour(p.Fin_Couverture), emi = jour(p.Date_Emission), mt = Math.round(+p.Montant_Prime * 100);
      const couv = fin - deb + 1, acquis = Math.max(0, Math.min(fin, ARRETE) - deb + 1);
      const emise = p.Statut_Emission === "Emise" && emi !== null && emi <= ARRETE;
      const pa = couv > 0 ? Math.round((mt * acquis) / couv) : null;
      return { p, mt, pa, pe: emise ? mt : 0, pena: emise ? mt - pa : 0, pane: emise ? 0 : pa,
        dateKo: deb === null || fin === null || fin < deb || (p.Statut_Emission === "Emise" && emi === null) };
    });
  }
  function controler(c) {
    const somme = (k) => c.reduce((t, x) => t + (x[k] || 0), 0), R = D.reference.centimes;
    const totaux = { pe: somme("pe"), pa: somme("pa"), pena: somme("pena"), pane: somme("pane") };
    const ids = c.map((x) => x.p.ID_Prime), doublons = ids.length - new Set(ids).size, manquants = ids.filter((i) => !i.trim()).length;
    const dates = c.filter((x) => x.dateKo).length, montants = c.filter((x) => Number.isNaN(x.mt) || x.mt < 0).length;
    const ecarts = c.filter((x) => x.pa === null || x.pe - x.pena + x.pane !== x.pa).length;
    const differents = [["PRIMES EMISES", "pe"], ["PRIMES ACQUISES", "pa"], ["PENA", "pena"], ["PANE", "pane"]].filter(([n, k]) => R[n] !== totaux[k]).length;
    return { totaux, regles: [
      { nom: ["Nombre de lignes", "Number of rows"], ok: c.length === D.reference.lignes, info: [`${c.length} reçues, ${D.reference.lignes} attendues`, `${c.length} received, ${D.reference.lignes} expected`] },
      { nom: ["Identifiants uniques et présents", "Identifiers present and unique"], ok: !doublons && !manquants, info: [`Doublons : ${doublons}, absents : ${manquants}`, `Duplicates: ${doublons}, missing: ${manquants}`] },
      { nom: ["Dates valides", "Valid dates"], ok: !dates, info: [`Dates en erreur : ${dates}`, `Wrong dates: ${dates}`] },
      { nom: ["Montants valides", "Valid amounts"], ok: !montants, info: [`Montants en erreur : ${montants}`, `Wrong amounts: ${montants}`] },
      { nom: ["Cohérence entre émis et acquis", "Issued and earned amounts agree"], ok: !ecarts, info: [`Lignes en écart : ${ecarts}`, `Rows with a gap: ${ecarts}`] },
      { nom: ["Totaux identiques à la référence", "Totals match the reference"], ok: !differents, info: [`Totaux différents : ${differents} sur 4`, `Different totals: ${differents} of 4`] },
    ] };
  }

  const euros = (c, signe) => (c / 100).toLocaleString(S.lang === "en" ? "en-GB" : "fr-FR", { style: "currency", currency: "EUR", signDisplay: signe ? "exceptZero" : "auto" });
  let choisi = "periode", anims = [];

  /* ---------- Affichage ---------- */
  function dessinerChoix() {
    const box = $("#anomalies"); box.querySelectorAll("label").forEach((n) => n.remove());
    Object.entries(CAS).forEach(([id, c]) => {
      const lab = el("label"), inp = el("input", null, { type: "radio", name: "anomalie", value: id });
      inp.checked = id === choisi; inp.addEventListener("change", () => { choisi = id; afficher(true); });
      lab.append(inp, el("span", L(c.nom))); box.append(lab);
    });
  }
  function afficher(anime) {
    const cas = CAS[choisi], calcul = calculer(cas.modif(D.primes)), { totaux, regles } = controler(calcul);
    const rates = regles.filter((r) => !r.ok).length;

    anims.forEach((a) => a.stop()); anims = [];
    $("#chaine").replaceChildren(...ENVS.map((e, i) => {
      const etat = !rates ? "ok" : i === 0 ? "ko" : "", li = el("li", null, etat ? { class: etat } : {}), rond = el("span", null, { class: "rond" });
      if (etat) rond.append(icone(etat === "ok"));
      li.append(rond, el("strong", L(NOMS[e])), el("small", !rates ? S.t("Nouvelle version", "New version") : i === 0 ? S.t("Livraison arrêtée", "Delivery stopped") : S.t("Version précédente gardée", "Previous version kept")));
      if (anime && S.motion && etat) anims.push(S.motion.animate(rond, { scale: [0.4, 1], opacity: [0, 1] }, { duration: 0.3, delay: i * 0.18, ease: [0.2, 0.7, 0.2, 1] }));
      return li;
    }));

    const ref = D.reference.centimes["PRIMES ACQUISES"], ecart = totaux.pa - ref;
    $("#constat").replaceChildren(L(cas.texte) + (rates ? S.t(" La production garde la dernière version validée.", " Production keeps the last validated version.") : ""));
    $("#calcule").textContent = euros(totaux.pa); $("#attendu").textContent = euros(ref); $("#ecart").textContent = euros(ecart, true);
    [$("#calcule"), $("#ecart")].forEach((n) => n.classList.toggle("faux", ecart !== 0));

    $("#controles").replaceChildren(...regles.map((r) => {
      const li = el("li", null, r.ok ? {} : { class: "ko" }), txt = el("span", L(r.nom));
      txt.append(el("small", L(r.info))); li.append(txt, el("b", r.ok ? S.t("Réussi", "Passed") : S.t("Échec", "Failed"))); return li;
    }));

    $("#primes tbody").replaceChildren(...calcul.map(({ p, mt, pa }) => {
      const touche = p.touche || [], tr = el("tr", null, touche.length ? { class: "touche" } : {});
      const cell = (tag, champ, texte, attrs) => { const c = el(tag, null, attrs); c.append(touche.includes(champ) ? el("mark", texte) : texte); return c; };
      tr.append(cell("th", "ID_Prime", p.ID_Prime, { scope: "row" }),
        cell("td", "Date_Emission", p.Date_Emission || (p.Statut_Emission === "Emise" ? S.t("Date absente", "No date") : S.t("Non émise", "Not issued"))),
        cell("td", "Debut_Couverture", p.Debut_Couverture), cell("td", "Fin_Couverture", p.Fin_Couverture),
        cell("td", "Montant_Prime", euros(mt), { class: "n" }), el("td", pa === null ? "" : euros(pa), { class: "n" }));
      return tr;
    }));
  }

  function dessinerHistorique() {
    const table = $("#livraisons"), tete = el("tr"), corps = el("tbody"), hd = el("thead");
    const fuseau = { timeZone: "Europe/Paris" }, loc = S.lang === "en" ? "en-GB" : "fr-FR";
    tete.append(el("td"));
    D.livraisons.forEach((x) => { const d = new Date(x.debut), th = el("th", d.toLocaleDateString(loc, { ...fuseau, day: "numeric", month: "short" }), { scope: "col" }); th.append(el("br"), d.toLocaleTimeString(loc, { ...fuseau, hour: "2-digit", minute: "2-digit" })); tete.append(th); });
    hd.append(tete);
    ENVS.forEach((e) => {
      const tr = el("tr"); tr.append(el("th", L(NOMS[e]), { scope: "row" }));
      D.livraisons.forEach((x) => {
        const r = x.env[e], td = el("td", null, { class: r === undefined ? "vide" : r ? "ok" : "ko" }), s = el("span");
        if (r !== undefined) s.append(icone(r));
        s.append(el("i", r === undefined ? S.t("Pas de livraison", "No delivery") : r ? S.t("Réussie", "Succeeded") : S.t("Échec", "Failed"), { class: "lu" }));
        td.append(s); tr.append(td);
      });
      corps.append(tr);
    });
    table.replaceChildren(hd, corps);
  }
  function dessinerPromotion() {
    const val = (t) => (S.lang === "en" ? t.replace(",", ".") : t);
    $("#detailPromotion tbody").replaceChildren(...D.promotion.map((x) => {
      const tr = el("tr"); tr.append(el("th", L(NOMS[x.env]), { scope: "row" }), ...[x.job, x.etl, x.reporting, x.dq.replace("/", S.t(" sur ", " of "))].map((v) => el("td", val(v), { class: "n" }))); return tr;
    }));
  }

  function tout(anime) { dessinerChoix(); afficher(anime); dessinerHistorique(); dessinerPromotion(); }
  S.onLang(() => tout(false));
  tout(true);
})();
