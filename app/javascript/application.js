// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails";
import "controllers";
import "game";
import "romajiToHiraganaMap";
import "kana_conversion";
import "images_index";
import "hamburger";

// PWA（#104）。service worker を登録する。中身は何もしない（app/views/pwa/service-worker.js）
if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("/service-worker.js");
}
