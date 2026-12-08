window.multiAssoWatchAndroidBack = function (handleBack) {
  if (!/Android/i.test(navigator.userAgent) ||
      !matchMedia('(display-mode: standalone)').matches ||
      typeof window.CloseWatcher !== 'function') {
    return null;
  }

  let watcher;
  let listening = true;

  function watch() {
    if (!listening || watcher) return;
    watcher = new window.CloseWatcher();
    watcher.addEventListener('close', () => {
      watcher = null;
      if (handleBack()) watch();
    }, {once: true});
  }

  watch();
  // After a back press at the root, leave a second press to the browser.
  // Interacting with the app again starts a new back sequence.
  window.addEventListener('pointerup', watch);

  return () => {
    listening = false;
    window.removeEventListener('pointerup', watch);
    watcher?.destroy();
  };
};
