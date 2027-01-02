/* Sutra Studio v8.0.0 Offline Service Worker (cache-first for same-origin static assets) */
const CACHE_NAME = "sutra-v8.0.0";
const PRECACHE_ASSETS = [
  "./",
  "./index.html",
  "./studio.html",
  "./playground.html",
  "./sutra.wasm",
  "./manifest.json",
  "./sutra_logo.svg",
  "./sutra_logo.png",
  "./sutra_logo_dark.png",
  "./sutra_icon.png",
  "./sutra_icon_192.png",
  "./sutra_icon_512.png"
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(PRECACHE_ASSETS))
  );
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k))
      )
    )
  );
  self.clients.claim();
});

self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET") return;
  let url;
  try {
    url = new URL(req.url);
  } catch {
    return;
  }
  // Never intercept cross-origin requests or local Studio native backend API calls
  if (url.origin !== self.location.origin) return;
  if (url.pathname.startsWith("/api/")) return;

  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req).then((resp) => {
        if (resp && resp.ok && resp.type === "basic") {
          const clone = resp.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, clone));
        }
        return resp;
      }).catch(() => {
        if (req.mode === "navigate") {
          return caches.match("./studio.html") || caches.match("./index.html");
        }
        return Response.error();
      });
    })
  );
});
