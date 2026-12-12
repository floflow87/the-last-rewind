/* The Last Rewind - site vitrine */
(() => {
  // Adresse de la démo web (export Godot déployé sur Render) : à renseigner.
  const DEMO_URL = "https://play.thelastrewind.com";

  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];

  // ---------- liens vers la démo ----------
  for (const a of $$("[data-demo]")) {
    if (DEMO_URL) a.href = DEMO_URL;
    else a.href = "#jouer";
  }

  // ---------- magnétoscope : compteur de bande et chapitre ----------
  const osd = $("#osd"), tc = $("#tc"), chap = $("#osdChap"), mode = $("#osdMode");
  const sections = $$("main > section[data-chap]");
  const TAPE_SECONDS = 93 * 60;            // la bande dure 1 h 33, comme un bon film d'action
  const fmt = (s) => {
    s = Math.max(0, Math.round(s));
    const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = s % 60;
    return `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}:${String(x).padStart(2, "0")}`;
  };
  const progress = () => {
    const max = document.documentElement.scrollHeight - innerHeight;
    return max > 0 ? scrollY / max : 0;
  };
  let rewinding = false;
  const onScroll = () => {
    osd.classList.toggle("is-solid", scrollY > 40);
    if (rewinding) return;
    tc.textContent = fmt(progress() * TAPE_SECONDS);
    const mid = innerHeight * 0.4;
    let cur = sections[0];
    for (const s of sections) if (s.getBoundingClientRect().top <= mid) cur = s;
    chap.textContent = cur.dataset.chap;
  };
  addEventListener("scroll", onScroll, { passive: true });
  onScroll();

  // ---------- rembobinage ----------
  const vhs = $("#vhs"), vhsTc = $("#vhsTc");
  $("#rewind").addEventListener("click", () => {
    if (reduce) { scrollTo(0, 0); return; }
    rewinding = true;
    const y0 = scrollY, t0 = performance.now(), dur = 1700, tape0 = progress() * TAPE_SECONDS;
    document.documentElement.style.scrollBehavior = "auto";
    document.body.classList.add("is-rewinding");
    vhs.classList.add("is-on");
    mode.textContent = "REW";
    const step = (now) => {
      const k = Math.min(1, (now - t0) / dur);
      const e = k < .5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2;
      scrollTo(0, y0 * (1 - e));
      const t = fmt(tape0 * (1 - e));
      vhsTc.textContent = t; tc.textContent = t;
      if (k < 1) requestAnimationFrame(step);
      else {
        rewinding = false;
        document.body.classList.remove("is-rewinding");
        vhs.classList.remove("is-on");
        mode.textContent = "PLAY";
        document.documentElement.style.scrollBehavior = "";
        onScroll();
        replayOpening();
      }
    };
    requestAnimationFrame(step);
  });
  function replayOpening() {
    for (const el of $$(".open-art, .logo-main")) {
      el.style.animation = "none"; void el.offsetWidth; el.style.animation = "";
    }
  }

  // ---------- apparitions ----------
  // (les captures automatiques ne défilent pas : rien à cacher pour elles)
  if (!reduce && !navigator.webdriver && "IntersectionObserver" in window) {
    const targets = $$("main > section:not(.open) :is(.h2, .lead, .tear-date, .tear-text p, .rules-list li, .shard, .stratum, .strata-list li, .shot, .features > div, .acts-list li, .end-copy, .paladium-fig)");
    const io = new IntersectionObserver((ents) => {
      for (const en of ents) if (en.isIntersecting) { en.target.classList.add("is-in"); io.unobserve(en.target); }
    }, { rootMargin: "0px 0px -8% 0px" });
    targets.forEach((el, i) => {
      if (el.getBoundingClientRect().top < innerHeight) return;   // déjà visible : on ne cache rien
      el.classList.add("reveal");
      el.style.transitionDelay = `${(i % 4) * 70}ms`;
      io.observe(el);
    });
  }

  // ---------- spoilers ----------
  for (const li of $$("[data-spoiler]")) {
    $(".spoiler-btn", li).addEventListener("click", () => li.classList.add("is-open"));
  }

  // ---------- choix de l'Égaré ----------
  const HEROES = {
    nyssa: { name: "Sheira des Sables", origin: "Un royaume antique qui n'a jamais existé", style: "Deux sabres courbes · rapide · tout en esquives",
      stats: [["Vitesse", 4], ["Puissance", 2], ["Portée", 3]], supers: ["Tempête de lames", "Chute de la dune"], fit: .8 },
    gravel: { name: "Sergent Walker", origin: "Une guerre dans la jungle, en 1985", style: "Fusil à pompe · lent · chaque coup fait mal",
      stats: [["Vitesse", 2], ["Puissance", 5], ["Portée", 4]], supers: ["Salve dévastatrice", "Largage"], fit: .8 },
    wu: { name: "Maître Bu", origin: "Un tournoi clandestin, Hong Kong, 1974", style: "Mains nues · très vif · enchaînements sans fin",
      stats: [["Vitesse", 5], ["Puissance", 3], ["Portée", 2]], supers: ["Cent poings du dragon", "Chute du phénix"], fit: 1.02 },
    cyborg: { locked: true, name: "Bobine à venir", origin: "Un flic cyborg, arrivé d'une mégapole de 2090 où la loi est automatisée",
      style: "Le projecteur ne l'a pas encore montré" },
    barbare: { locked: true, name: "Bobine à venir", origin: "Une barbare, arrachée à une ère de magie et d'acier",
      style: "Le projecteur ne l'a pas encore montrée" },
    agent: { locked: true, name: "Bobine à venir", origin: "Une agente des années 90, capable de tout réparer avec trois fois rien",
      style: "Le projecteur ne l'a pas encore montrée" },
  };
  // planches animées (générées par tools/prep_assets.py)
  const SHEETS = {"nyssa": {"file": "nyssa.webp", "frames": 119, "w": 265, "h": 223, "cols": 12, "fps": 12.0, "feet_x": 0.506, "feet_y": 0.95}, "gravel": {"file": "gravel.webp", "frames": 119, "w": 280, "h": 223, "cols": 12, "fps": 12.0, "feet_x": 0.33, "feet_y": 0.95}, "wu": {"file": "wu.webp", "frames": 120, "w": 340, "h": 222, "cols": 12, "fps": 12.0, "feet_x": 0.624, "feet_y": 0.89}};
  const canvas = $("#heroCanvas"), ctx = canvas.getContext("2d");
  const sheets = {};
  let cur = "nyssa", t0 = 0, raf = 0;

  function loadSheet(id) {
    if (sheets[id]) return sheets[id];
    const m = SHEETS[id];
    sheets[id] = new Promise((ok) => {
      const img = new Image();
      img.onload = () => ok({ ...m, img });
      img.src = `assets/heroes/${m.file}`;
    });
    return sheets[id];
  }

  function size() {
    const r = canvas.getBoundingClientRect(), d = Math.min(devicePixelRatio || 1, 2);
    canvas.width = Math.round(r.width * d); canvas.height = Math.round(r.height * d);
  }

  function draw(m, fit) {
    const W = canvas.width, H = canvas.height;
    ctx.clearRect(0, 0, W, H);
    const el = (performance.now() - t0) / 1000;
    let f = el * m.fps;
    if (reduce) f = m.frames - 1;
    const fi = Math.min(Math.floor(f), m.frames - 1);
    const dh = H * .78 * fit, k = dh / m.h, dw = m.w * k;
    const fx = W * .5, fy = H * .93;
    const x = fx - dw * m.feet_x, y = fy - dh * m.feet_y;
    // ombre au sol
    ctx.fillStyle = "rgba(0,0,0,.45)";
    ctx.beginPath(); ctx.ellipse(fx, fy, dh * .2, dh * .035, 0, 0, Math.PI * 2); ctx.fill();
    const src = (i) => [(i % m.cols) * m.w, Math.floor(i / m.cols) * m.h, m.w, m.h];
    ctx.drawImage(m.img, ...src(fi), x, y, dw, dh);
    // fondu vers l'image suivante : 12 i/s qui paraissent fluides
    if (fi < m.frames - 1 && !reduce) {
      ctx.globalAlpha = f - fi;
      ctx.drawImage(m.img, ...src(fi + 1), x, y, dw, dh);
      ctx.globalAlpha = 1;
    }
  }

  function play(id) {
    cancelAnimationFrame(raf);
    const h = HEROES[id];
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    if (h.locked) return;
    loadSheet(id).then((m) => {
      if (cur !== id) return;
      t0 = performance.now();
      const loop = () => { draw(m, h.fit); if (cur === id) raf = requestAnimationFrame(loop); };
      loop();
    });
  }

  function select(id, animate = true) {
    cur = id;
    const h = HEROES[id];
    for (const b of $$(".reel")) {
      const on = b.dataset.hero === id;
      b.classList.toggle("is-on", on); b.setAttribute("aria-selected", on);
    }
    $("#heroName").textContent = h.name;
    $("#heroOrigin").textContent = h.origin;
    $("#heroStyle").textContent = h.style;
    $("#heroStats").innerHTML = (h.stats || []).map(([n, v]) =>
      `<div><dt>${n}</dt><dd aria-label="${v} sur 5">${[1, 2, 3, 4, 5].map((i) => `<i class="${i <= v ? "on" : ""}"></i>`).join("")}</dd></div>`).join("");
    $("#heroSupers").innerHTML = h.supers ? `Supers : <b>${h.supers[0]}</b> au sol, <b>${h.supers[1]}</b> en plein saut.` : "";
    $("#heroReplay").hidden = !!h.locked;
    if (animate) play(id);
  }

  for (const b of $$(".reel")) b.addEventListener("click", () => select(b.dataset.hero));
  $(".reels").addEventListener("keydown", (e) => {
    if (!["ArrowRight", "ArrowLeft"].includes(e.key)) return;
    const bs = $$(".reel"), i = bs.findIndex((b) => b.dataset.hero === cur);
    const n = bs[(i + (e.key === "ArrowRight" ? 1 : bs.length - 1)) % bs.length];
    n.focus(); select(n.dataset.hero); e.preventDefault();
  });
  $("#heroReplay").addEventListener("click", () => play(cur));

  size();
  addEventListener("resize", () => { size(); });
  // la planche se charge quand le sélecteur approche de l'écran
  const pio = new IntersectionObserver((ents) => {
    if (ents[0].isIntersecting) { select(cur); pio.disconnect(); }
  }, { rootMargin: "400px" });
  pio.observe($("#picker"));
  select(cur, false);
})();
