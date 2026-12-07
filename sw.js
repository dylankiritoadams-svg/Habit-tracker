const CACHE = 'habits-v8';
const ASSETS = ['./', './index.html', './manifest.json', './icon.svg'];
// Fonts and cover images rarely change, so they come from the cache first.
const STATIC_HOSTS = ['fonts.googleapis.com', 'fonts.gstatic.com', 'covers.openlibrary.org', 'static.tvmaze.com'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(ASSETS)));
  self.skipWaiting();
});

self.addEventListener('activate', e => {
  e.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

function store(req, res) {
  const copy = res.clone();
  caches.open(CACHE).then(c => c.put(req, copy));
  return res;
}

self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET') return;
  const url = new URL(e.request.url);
  const sameOrigin = url.origin === self.location.origin;
  const staticHost = STATIC_HOSTS.includes(url.hostname) || url.hostname.endsWith('.mzstatic.com');
  if (!sameOrigin && !staticHost) return;          // cover searches go straight to the network

  if (staticHost) {
    e.respondWith(caches.match(e.request).then(hit => hit || fetch(e.request).then(res => store(e.request, res))));
    return;
  }
  // The app itself: network first, so edits show up on refresh; the cache is the offline fallback.
  e.respondWith(
    fetch(e.request)
      .then(res => store(e.request, res))
      .catch(() => caches.match(e.request).then(r => r || caches.match('./index.html')))
  );
});
