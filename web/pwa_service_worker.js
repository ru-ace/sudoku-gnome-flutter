// Кэширующий service worker для PWA. Flutter 3.50 генерирует только
// шунт-воркер, который сам себя разрегистрирует, поэтому офлайн и
// installability обеспечивает этот файл.
'use strict';

const CACHE_PREFIX = 'sudoku-pwa-';
const MANIFEST = 'precache_manifest.json';

async function currentEntries() {
  const response = await fetch(MANIFEST, { cache: 'no-store' });
  if (!response.ok) throw new Error('Cannot read precache manifest');
  return (await response.json()).entries;
}

async function currentCacheName(entries) {
  const main = entries.find((entry) => entry.url.startsWith('main.dart.'));
  return CACHE_PREFIX + (main ? main.hash : 'v1');
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const entries = await currentEntries();
      const cache = await caches.open(await currentCacheName(entries));
      const urls = new Set(
        entries.map((entry) =>
          new URL(entry.url, self.registration.scope).toString(),
        ),
      );
      urls.add(new URL('index.html', self.registration.scope).toString());
      await cache.addAll([...urls]);
      await self.skipWaiting();
    })(),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      let keep = null;
      try {
        keep = await currentCacheName(await currentEntries());
      } catch (_) {
        // При отсутствии манифеста оставляем все существующие кэши.
      }
      if (keep) {
        const names = await caches.keys();
        await Promise.all(
          names
            .filter((name) => name.startsWith(CACHE_PREFIX) && name !== keep)
            .map((name) => caches.delete(name)),
        );
      }
      await self.clients.claim();
    })(),
  );
});

// Страница просит активировать уже установленного waiting-воркера, чтобы не
// ждать закрытия всех вкладок и не показывать повторный toast «доступна новая
// версия».
self.addEventListener('message', (event) => {
  if (event.data && event.data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  }
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  if (request.mode === 'navigate') {
    event.respondWith(
      (async () => {
        try {
          const response = await fetch(request);
          const cache = await caches.open(await currentCacheName(await currentEntries()));
          cache.put(new URL('index.html', self.registration.scope).toString(), response.clone());
          return response;
        } catch (_) {
          const fallback = await caches.match(
            new URL('index.html', self.registration.scope).toString(),
          );
          return fallback || Response.error();
        }
      })(),
    );
    return;
  }

  event.respondWith(
    (async () => {
      const cached = await caches.match(request, { ignoreSearch: true });
      if (cached) return cached;
      return fetch(request);
    })(),
  );
});
