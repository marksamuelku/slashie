// The home page's workspace slider: a panel wipe between pastel slides, each replaying its
// workspace opening. Autoplays until paused or while a tile has keyboard focus; a tile click, hotkey,
// arrow key or swipe holds it for a while.
const hero = document.querySelector(".hero");
const slides = [...hero.querySelectorAll(".slide")];
const tiles = [...hero.querySelectorAll(".ws-tile")];
const pause = hero.querySelector(".pause");
const picker = hero.querySelector(".ws-tiles");
const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
const CYCLE_MS = 7000;
const PAUSE_MS = 9000;
// Measured coverage of the outgoing slide over its 970 ms wipe: slow start, rush, soft settle.
const COVER = [[0, 0], [0.031, 0.006], [0.134, 0.012], [0.206, 0.023], [0.278, 0.047], [0.34, 0.07], [0.412, 0.105], [0.485, 0.158], [0.546, 0.246], [0.583, 0.55], [0.62, 0.825], [0.69, 0.9], [0.79, 0.94], [0.85, 0.956], [0.93, 0.975], [1, 1]];
// How far each layer travels, as a share of the hero's width: the tiles fly farther than the word.
const DEPTH = { word: 0.4, "screen-layer": 0.15, tiles: 0.55, corner: 0.75 };

let current = 0;
let busy = false;
// The slide last chosen during a wipe, shown once the wipe ends.
let queued = null;
let lastInput = -Infinity;
let paused = false;

function cover(t) {
  const i = COVER.findIndex(([at]) => at >= t);
  if (i <= 0) return 0;
  const [t0, c0] = COVER[i - 1];
  const [t1, c1] = COVER[i];
  const k = (t - t0) / (t1 - t0);
  return c0 + (c1 - c0) * k * k * (3 - 2 * k);
}

const layers = (slide) => Object.entries(DEPTH).map(([name, f]) => [slide.querySelector("." + name), f]);

function replay(slide, delay) {
  slide.classList.add("replay");
  setTimeout(() => slide.classList.remove("replay"), delay);
}

function select(i) {
  tiles.forEach((tile, j) => tile.setAttribute("aria-pressed", String(i === j)));
  hero.style.background = slides[i].style.getPropertyValue("--bg");
  document.querySelector('meta[name="theme-color"]').content = slides[i].style.getPropertyValue("--bg");
}

function go(i, dir) {
  if (busy) {
    queued = [i, dir];
    return;
  }
  if (i === current) return;
  const from = slides[current];
  const to = slides[i];
  select(i);
  current = i;
  if (reduced) {
    from.hidden = true;
    to.hidden = false;
    return;
  }
  busy = true;
  to.classList.add("replay");
  to.hidden = false;
  to.style.zIndex = 1;
  const width = hero.clientWidth;
  const out = layers(from);
  const into = layers(to);
  const start = performance.now();
  setTimeout(() => to.classList.remove("replay"), 520);
  requestAnimationFrame(function step(now) {
    const t = (now - start) / 970;
    const c = cover(Math.min(t, 1));
    from.style.clipPath = dir > 0 ? `inset(0 ${c * 100}% 0 0)` : `inset(0 0 0 ${c * 100}%)`;
    for (const [el] of out) el.style.transform = `translateX(${-dir * c * 0.14 * width}px)`;
    const k0 = Math.min(Math.max((t - 0.5) / 0.42, 0), 1);
    const k = 1 - (1 - k0) * (1 - k0);
    for (const [el, f] of into) el.style.transform = `translateX(${dir * (1 - k) * f * width}px)`;
    if (t < 1) return requestAnimationFrame(step);
    from.hidden = true;
    from.style.clipPath = "";
    for (const [el] of [...out, ...into]) el.style.transform = "";
    to.style.zIndex = "";
    busy = false;
    const next = queued;
    queued = null;
    if (next) go(...next);
  });
}

function userGo(i, dir) {
  lastInput = performance.now();
  go(i, dir ?? (i > current ? 1 : -1));
}

tiles.forEach((tile, i) => tile.addEventListener("click", () => userGo(i)));

addEventListener("keydown", (e) => {
  const n = Number(e.code.replace("Digit", ""));
  if (e.ctrlKey && e.altKey && e.metaKey && n >= 1 && n <= slides.length) {
    e.preventDefault();
    userGo(n - 1);
  }
});

// Arrow keys move between the tiles only while one has focus, so they still scroll the page.
picker.addEventListener("keydown", (e) => {
  const step = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
  if (!step) return;
  e.preventDefault();
  const i = (tiles.indexOf(document.activeElement) + slides.length + step) % slides.length;
  userGo(i, step);
  tiles[i].focus();
});

let down = null;
hero.addEventListener("pointerdown", (e) => (down = !e.isPrimary || e.target.closest("a, button") ? null : [e.clientX, e.clientY]));
// A touch scroll cancels the pointer, so its start mustn't turn the next pointerup into a swipe.
addEventListener("pointercancel", () => (down = null));
addEventListener("pointerup", (e) => {
  // A second finger's lift says nothing about where the first one went.
  if (!down || !e.isPrimary) return;
  const dx = e.clientX - down[0];
  const dy = e.clientY - down[1];
  down = null;
  if (Math.abs(dx) > 45 && Math.abs(dx) > Math.abs(dy)) {
    const step = dx < 0 ? 1 : -1;
    userGo(((queued?.[0] ?? current) + slides.length + step) % slides.length, step);
  }
});

// Zoomed in, a sideways drag has to pan the page: the browser takes it and cancels the pointer, so it
// never counts as a swipe.
visualViewport.addEventListener("resize", () => (hero.style.touchAction = visualViewport.scale > 1 ? "auto" : ""));

if (!reduced) {
  pause.hidden = false;
  pause.addEventListener("click", () => {
    paused = !paused;
    pause.toggleAttribute("data-paused", paused);
    pause.setAttribute("aria-label", paused ? "Play the slideshow" : "Pause the slideshow");
  });
  const width = hero.clientWidth;
  for (const [el, f] of layers(slides[0])) {
    el.animate([{ transform: `translateX(${f * width}px)` }, { transform: "none" }], { duration: 900, easing: "cubic-bezier(0.22, 0.8, 0.3, 1)" });
  }
  replay(slides[0], 300);
  setInterval(() => {
    if (!paused && !picker.querySelector(":focus-visible") && !document.hidden && performance.now() - lastInput > PAUSE_MS) go((current + 1) % slides.length, 1);
  }, CYCLE_MS);
}
