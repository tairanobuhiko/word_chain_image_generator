// PWA（#104）の service worker。何もしない（通信を横取りせず、画面の部品も手元に残さない）
// 置いておくと、古い Android の Chrome でも「アプリをインストール」が出やすくなる。公開した新しい版は、すぐに反映される
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()));
