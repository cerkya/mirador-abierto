if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('/ver/sw.js', { scope: '/ver/' }).catch(() => {});
}

if (!/Android/i.test(navigator.userAgent)) {
  const ios = /iPhone|iPad|iPod/i.test(navigator.userAgent);
  for (const boton of document.querySelectorAll('a[data-app]')) {
    boton.href = ios ? boton.dataset.app : '#instalar';
  }
}
