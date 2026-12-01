'use strict';
const CACHE='esnad-shell-v20261201-offline-1';
const FILES=['/','/manifest.webmanifest','/icon.svg'];
self.addEventListener('install',event=>event.waitUntil((async()=>{const cache=await caches.open(CACHE);await cache.addAll(FILES.map(path=>new Request(path,{cache:'reload'})));await self.skipWaiting();})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{for(const key of await caches.keys()){if(key.startsWith('esnad-shell-')&&key!==CACHE)await caches.delete(key);}await self.clients.claim();})()));
self.addEventListener('fetch',event=>{
 const req=event.request,url=new URL(req.url);
 if(req.method!=='GET'||url.origin!==self.location.origin)return;
 // Cache only public, static interface resources; never cache auth, database or PDFs.
 if(req.mode==='navigate'&&(url.pathname==='/'||url.pathname==='/index.html')){
  event.respondWith((async()=>{try{const result=await fetch(req);if(result.ok){const cache=await caches.open(CACHE);await cache.put('/',result.clone());return result;}throw Error('Unavailable');}catch{const fallback=await caches.match('/',{cacheName:CACHE});return fallback||new Response('Offline: visit the site online first.',{status:503,headers:{'Content-Type':'text/plain; charset=utf-8'}});}})());
 }else if(FILES.includes(url.pathname)&&url.pathname!=='/'){
  event.respondWith((async()=>{const cache=await caches.open(CACHE);try{const r=await fetch(req);if(r.ok)await cache.put(url.pathname,r.clone());return r;}catch{return await cache.match(url.pathname)||new Response('',{status:503});}})());
 }
});