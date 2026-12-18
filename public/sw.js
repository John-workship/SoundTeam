// SoundTeam PWA: installability only, online-first behavior.
// Do not cache authenticated HTML, Supabase responses, API data, or user files.
// The application continues to load fresh content from the existing production
// deployment and Supabase backend whenever the device is online.

self.addEventListener("install", () => {
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(self.clients.claim());
});

// Intentionally no fetch handler: requests use the normal browser network
// path. This avoids stale authenticated screens and cached private data.
