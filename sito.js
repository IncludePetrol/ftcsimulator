// Sito di FTC Simulator: sceglie il download giusto per il computer di chi visita e
// legge da GitHub numero di versione, data e peso dei file dell'ultima release.
// I link di download funzionano anche senza questo script (puntano sempre all'ultima release).

const REPO = "IncludePetrol/ftcsimulator";
const DOWNLOAD = `https://github.com/${REPO}/releases/latest/download/`;

// ---------- sistema operativo ----------
function sistema() {
  const ua = navigator.userAgent;
  const piattaforma = (navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || "";
  if (/Android|iPhone|iPad|iPod/i.test(ua) || (/Mac/i.test(piattaforma) && navigator.maxTouchPoints > 1)) return "telefono";
  if (/Mac/i.test(piattaforma) || /Mac OS X/i.test(ua)) return "mac";
  if (/Win/i.test(piattaforma) || /Windows/i.test(ua)) return "windows";
  return "altro";
}

const so = sistema();
const principale = document.getElementById("scarica-principale");
const testo = document.getElementById("scarica-principale-testo");
const nota = document.getElementById("scarica-principale-nota");

if (so === "mac") {
  principale.href = DOWNLOAD + "FTCSimulator_macOS.zip";
  testo.textContent = "Scarica per Mac";
  nota.innerHTML = 'Intel e Apple Silicon<span data-peso="FTCSimulator_macOS.zip"></span>';
} else if (so === "telefono") {
  principale.href = "#scarica";
  testo.textContent = "Scarica";
  nota.textContent = "Windows e Mac";
  document.getElementById("avviso-telefono").hidden = false;
}

// scheda consigliata nella sezione Scarica
const consigliata = so === "mac" ? "mac" : "windows";
document.querySelector(`.scheda[data-sistema="${consigliata}"]`)?.classList.add("consigliata");
if (so === "mac") {
  const etichettaMac = document.querySelector('.scheda[data-sistema="mac"] .etichetta');
  const etichettaWin = document.querySelector('.scheda[data-sistema="windows"] .etichetta');
  etichettaMac.textContent = "Per il tuo Mac";
  etichettaMac.classList.remove("etichetta-spenta");
  etichettaWin.classList.add("etichetta-spenta");
}

// ---------- linguette dell'installazione ----------
const linguette = document.querySelectorAll(".linguetta");
function mostra(id) {
  linguette.forEach((l) => {
    const attiva = l.getAttribute("aria-controls") === id;
    l.setAttribute("aria-selected", attiva);
    document.getElementById(l.getAttribute("aria-controls")).hidden = !attiva;
  });
}
linguette.forEach((l) => l.addEventListener("click", () => mostra(l.getAttribute("aria-controls"))));
if (so === "mac") mostra("passi-mac");

// ---------- ultima release da GitHub ----------
// GitHub accetta 60 richieste all'ora per indirizzo: la risposta si tiene per la sessione.
function mb(byte) {
  return Math.round(byte / 1e6) + " MB";
}

function applica(rel) {
  document.querySelectorAll("[data-versione]").forEach((el) => {
    el.textContent = "Versione " + rel.tag_name.replace(/^v/, "");
  });
  const data = new Date(rel.published_at).toLocaleDateString("it-IT", { day: "numeric", month: "long", year: "numeric" });
  document.querySelectorAll("[data-data]").forEach((el) => (el.textContent = "uscita il " + data));
  const pesi = Object.fromEntries((rel.assets || []).map((a) => [a.name, a.size]));
  document.querySelectorAll("[data-peso]").forEach((el) => {
    const p = pesi[el.dataset.peso];
    if (p) el.textContent = mb(p);
  });
}

async function release() {
  try {
    const salvata = sessionStorage.getItem("release");
    if (salvata) return JSON.parse(salvata);
  } catch (e) { /* sessionStorage non disponibile */ }
  const r = await fetch(`https://api.github.com/repos/${REPO}/releases/latest`, {
    headers: { Accept: "application/vnd.github+json" },
  });
  if (!r.ok) throw new Error("GitHub " + r.status);
  const j = await r.json();
  const rel = { tag_name: j.tag_name, published_at: j.published_at, assets: j.assets.map((a) => ({ name: a.name, size: a.size })) };
  try { sessionStorage.setItem("release", JSON.stringify(rel)); } catch (e) { /* niente */ }
  return rel;
}

release().then(applica).catch(() => { /* restano i testi generici: i download funzionano lo stesso */ });
