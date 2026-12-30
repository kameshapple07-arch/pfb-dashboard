/* PFB service worker (BB-68/69): installable PWA + phone push notifications.
   BB-69: stale-while-revalidate cache (pfb-shell-v2) for the static app shell only, so the installed app opens fast.
   Supabase / API requests (supabase.co) and every other file always go straight to the network. */
var CACHE = "pfb-shell-v32";
var SUPABASE_JS = "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.49.8/dist/umd/supabase.min.js";
var SHELL = ["./", "./index.html", "./shop.html", "./manifest.json", "./pfb-logo.png", SUPABASE_JS];

self.addEventListener("install", function (event) {
  self.skipWaiting();
  event.waitUntil(caches.open(CACHE).then(function (cache) {
    return Promise.all(SHELL.map(function (u) { return cache.add(new Request(u, { cache: "reload", mode: u === SUPABASE_JS ? "cors" : "same-origin" })).catch(function () {}); }));
  }));
});

self.addEventListener("activate", function (event) {
  event.waitUntil(caches.keys().then(function (keys) {
    return Promise.all(keys.filter(function (k) { return k.indexOf("pfb-shell-") === 0 && k !== CACHE; }).map(function (k) { return caches.delete(k); }));
  }).then(function () { return self.clients.claim(); }));
});

function shellKey(request, url) {
  var scopePath = new URL(self.registration.scope).pathname; // e.g. /pfb-dashboard/
  if (url.origin !== self.location.origin) return null;
  if (request.mode === "navigate") {
    if (url.pathname === scopePath || url.pathname === scopePath + "index.html") return "./index.html";
    if (url.pathname === scopePath + "shop.html") return "./shop.html";
    return null;
  }
  var rel = url.pathname.indexOf(scopePath) === 0 ? "./" + url.pathname.slice(scopePath.length) : null;
  if (rel === "./index.html" || rel === "./shop.html" || rel === "./manifest.json" || rel === "./pfb-logo.png") return rel;
  return null;
}

self.addEventListener("fetch", function (event) {
  var request = event.request;
  if (request.method !== "GET") return;
  var url = new URL(request.url);
  if (/(^|\.)supabase\.co$/.test(url.hostname)) return; // never cache Supabase / API
  if (url.href === SUPABASE_JS) {
    // BB-69: version-pinned library, cache-first so web sign-in starts fast on repeat launches.
    event.respondWith(caches.open(CACHE).then(function (cache) {
      return cache.match(SUPABASE_JS).then(function (cached) {
        return cached || fetch(request).then(function (res) {
          if (res && (res.ok || res.type === "opaque")) cache.put(SUPABASE_JS, res.clone()).catch(function () {});
          return res;
        });
      });
    }));
    return;
  }
  var key = shellKey(request, url);
  if (!key) return;
  event.respondWith(caches.open(CACHE).then(function (cache) {
    return cache.match(key).then(function (cached) {
      var fresh = fetch(request).then(function (res) {
        if (res && res.ok && res.type === "basic") cache.put(key, res.clone()).catch(function () {});
        return res;
      });
      if (cached) {
        event.waitUntil(fresh.catch(function () {}));
        return cached;
      }
      return fresh;
    });
  }));
});

self.addEventListener("push", function (event) {
  var data = {};
  if (event.data) {
    try { data = event.data.json(); } catch (e) { data = { body: event.data.text() }; }
  }
  var title = data.title || "Personal Finance Buddy";
  var options = {
    body: data.body || "You have a new reminder.",
    icon: data.icon || "./pfb-logo.png",
    badge: data.badge || "./pfb-logo.png",
    tag: data.tag || "pfb-reminder",
    renotify: true,
    data: { url: data.url || "./index.html" }
  };
  event.waitUntil(self.registration.showNotification(title, options));
});

self.addEventListener("notificationclick", function (event) {
  event.notification.close();
  var target = new URL((event.notification.data && event.notification.data.url) || "./index.html", self.registration.scope).href;
  event.waitUntil(self.clients.matchAll({ type: "window", includeUncontrolled: true }).then(function (list) {
    for (var i = 0; i < list.length; i++) {
      var c = list[i];
      if (c.url.indexOf(self.registration.scope) === 0 && "focus" in c) return c.focus();
    }
    if (self.clients.openWindow) return self.clients.openWindow(target);
  }));
});
