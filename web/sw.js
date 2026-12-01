/**
 * Service Worker - 离线缓存支持
 */
const CACHE_NAME = 'ssq-app-v2';
const CACHE_ASSETS = [
  './',
  './index.html',
  './css/style.css',
  './js/core.js',
  './js/app.js',
  './js/vendor/chart.umd.min.js',
  './data/ssq_history.json',
  './assets/lucky_win.mp4',
  './manifest.json',
];

// 安装：预缓存核心资源
self.addEventListener('install', function (event) {
  event.waitUntil(
    caches.open(CACHE_NAME).then(function (cache) {
      return cache.addAll(CACHE_ASSETS).catch(function () {});
    }).then(function () { self.skipWaiting(); })
  );
});

// 激活：清理旧缓存
self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.map(function (key) {
        if (key !== CACHE_NAME) return caches.delete(key);
      }));
    }).then(function () { self.clients.claim(); })
  );
});

// 请求拦截：网络优先，失败回退缓存
self.addEventListener('fetch', function (event) {
  if (event.request.method !== 'GET') return;
  event.respondWith(
    fetch(event.request).then(function (response) {
      if (response && response.status === 200) {
        const copy = response.clone();
        caches.open(CACHE_NAME).then(function (cache) {
          cache.put(event.request, copy);
        });
      }
      return response;
    }).catch(function () {
      return caches.match(event.request);
    })
  );
});
