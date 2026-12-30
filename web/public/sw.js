// PangmiClock Web Dial Offline Service Worker (spec §8b.3)
// App-shell precache + cache-first hashed assets + network-first navigation fallback.
const CACHE_NAME = "pangmiclock-web-v2";

function basePath() {
  return new URL("./", self.registration.scope).pathname;
}

self.addEventListener("install", (event) => {
  const base = basePath();
  const shell = [base, `${base}index.html`, `${base}manifest.webmanifest`];
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(shell)).then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);

  // Never intercept cross-origin APIs (Open-Meteo, BigDataCloud); client handles localStorage cache.
  if (url.origin !== self.location.origin) return;

  // Navigation requests: network-first, fallback to cached app shell offline
  if (req.mode === "navigate") {
    const base = basePath();
    event.respondWith(
      fetch(req)
        .then((res) => {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((c) => c.put(`${base}index.html`, copy));
          return res;
        })
        .catch(() => caches.match(`${base}index.html`).then((r) => r || caches.match(base)))
    );
    return;
  }

  // Static assets: cache-first, populate on miss
  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req).then((res) => {
        if (res.ok && res.type === "basic") {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((c) => c.put(req, copy));
        }
        return res;
      });
    })
  );
});
