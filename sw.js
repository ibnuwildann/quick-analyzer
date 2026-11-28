const CACHE_NAME = 'qa-shell-v1';
const SHARE_CACHE = 'qa-shared-v1';
const SHELL_ASSETS = [
  './',
  './index.html',
  './manifest.json',
  './icon-192.png',
  './icon-512.png'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(SHELL_ASSETS)).catch(() => {})
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((k) => k !== CACHE_NAME && k !== SHARE_CACHE)
          .map((k) => caches.delete(k))
      )
    )
  );
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url);

  if (url.origin !== self.location.origin) {
    return;
  }

  if (event.request.method === 'POST' && url.searchParams.get('shared') === '1') {
    event.respondWith((async () => {
      try {
        const formData = await event.request.formData();
        let file = formData.get('media');
        if (!(file instanceof File) || file.size === 0) {
          for (const [, val] of formData.entries()) {
            if (val instanceof File && val.size > 0) {
              file = val;
              break;
            }
          }
        }
        if (file instanceof File && file.size > 0) {
          const shareCache = await caches.open(SHARE_CACHE);
          const sharedKey = new URL('./__shared_image__', self.registration.scope).href;
          await shareCache.put(
            sharedKey,
            new Response(file, {
              headers: { 'Content-Type': file.type || 'image/png' }
            })
          );
        }
      } catch (e) {}
      const redirectUrl = new URL('./?shared=ready&t=' + Date.now(), self.registration.scope).href;
      return Response.redirect(redirectUrl, 303);
    })());
    return;
  }

  if (event.request.method !== 'GET') {
    return;
  }

  if (event.request.mode === 'navigate' || url.pathname.endsWith('/index.html')) {
    event.respondWith(
      fetch(event.request)
        .then((resp) => {
          const copy = resp.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy)).catch(() => {});
          return resp;
        })
        .catch(() => caches.match(event.request).then((m) => m || caches.match('./index.html')))
    );
    return;
  }

  event.respondWith(
    caches.match(event.request).then((cached) => {
      return cached || fetch(event.request).then((resp) => {
        if (resp && resp.status === 200) {
          const copy = resp.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy)).catch(() => {});
        }
        return resp;
      });
    })
  );
});
