// Browser-side binding for the dedicated forum push worker.
(() => {
  const scope = '/talk-push/';
  const cacheName = 'multiasso-talk-push-v1';
  const ownerUrl = scope + 'owner';
  const generationKey = 'multiasso.talk.push.generation';
  let registration;
  let binding = '';
  let localGeneration = '';
  const generation = () => {
    try { return localStorage.getItem(generationKey) || localGeneration; }
    catch (_) { return localGeneration; }
  };
  const live = attempt => binding === attempt.binding && generation() === attempt.generation;
  const capabilities = () => {
    const ios = /iP(ad|hone|od)/.test(navigator.userAgent) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    if (ios && !navigator.standalone && !matchMedia('(display-mode: standalone)').matches) return 'install';
    if (!window.isSecureContext || !window.caches || !navigator.serviceWorker ||
        !window.PushManager || !window.Notification) return 'unsupported';
    return Notification.permission === 'denied' ? 'denied' : 'ready';
  };
  async function owner() {
    const cache = await caches.open(cacheName);
    const result = await cache.match(ownerUrl);
    return result ? result.json() : null;
  }
  async function worker() {
    if (!registration) registration = navigator.serviceWorker.register(
      scope + 'sw.js', {scope, updateViaCache: 'none'}
    ).catch(e => { registration = null; throw e; });
    const reg = await registration;
    if (!reg.active) {
      const candidate = reg.installing || reg.waiting;
      if (!candidate) throw new Error('Worker indisponible');
      await new Promise((resolve, reject) => {
        const changed = () => {
          if (candidate.state === 'activated') resolve();
          else if (candidate.state === 'redundant') reject(new Error('Installation impossible'));
          else return;
          candidate.removeEventListener('statechange', changed);
        };
        candidate.addEventListener('statechange', changed);
        changed();
      });
    }
    return reg;
  }
  async function detach() {
    if (!window.caches || !navigator.serviceWorker) return '';
    localGeneration = crypto.randomUUID();
    try { localStorage.setItem(generationKey, localGeneration); } catch (_) {}
    let current, cacheCleared = false;
    try {
      current = await owner();
      const cache = await caches.open(cacheName);
      await cache.delete(ownerUrl);
      cacheCleared = true;
    } catch (_) {
      // Private browsing may restrict cache storage. Still revoke the endpoint.
    }
    // getRegistration(scope) can otherwise return Flutter's root worker.
    try {
      const reg = await navigator.serviceWorker.getRegistration(scope);
      if (reg && new URL(reg.scope).pathname === scope) {
        const sub = await reg.pushManager?.getSubscription();
        if (sub) await sub.unsubscribe();
        if (reg.getNotifications) {
          for (const notification of await reg.getNotifications()) notification.close();
        }
      }
    } catch (error) {
      if (!cacheCleared) throw error;
    }
    return current ? JSON.stringify(current) : '';
  }
  async function bind(memberId, associationId) {
    const next = memberId + ':' + associationId;
    const prev = binding;
    binding = next;
    if (capabilities() === 'unsupported' || capabilities() === 'install') return;
    const current = await owner();
    if ((prev && prev !== next) ||
        (current && next !== current.memberId + ':' + current.associationId)) await detach();
  }
  const pending = new Map();
  const channels = owner => owner.channels || ['forum']; // Previously registered for forum only.
  let writing = Promise.resolve();
  function updateOwner(fn) {
    if (navigator.locks) return navigator.locks.request('multiasso-push-owner', fn);
    const action = writing.then(fn, fn);
    writing = action.catch(() => {});
    return action;
  }
  window.multiAssoTalkPush = {
    async bind(memberId, associationId) { await bind(memberId, associationId); },
    async prepare(memberId, associationId, channel = 'forum') {
      const support = capabilities();
      if (support !== 'ready') return support;
      await bind(memberId, associationId);
      const reg = await worker();
      const sub = await reg.pushManager.getSubscription();
      const current = await owner();
      return sub && current?.endpoint === sub.endpoint &&
        current.memberId === memberId && current.associationId === associationId && channels(current).includes(channel) ? 'enabled' : 'ready';
    },
    async subscribe(key, memberId, associationId, channel = 'forum') {
      const attempt = {binding: memberId + ':' + associationId, generation: generation()};
      if (!live(attempt)) throw new Error('Session modifiée');
      // Invoke before the first await so Safari retains the tap's user activation.
      if (await Notification.requestPermission() !== 'granted') return '';
      const reg = await worker();
      let subscription = await reg.pushManager.getSubscription();
      if (!live(attempt)) throw new Error('Session modifiée');
      if (!subscription) {
        const bytes = Uint8Array.from(atob(key.replace(/-/g,'+').replace(/_/g,'/')), c => c.charCodeAt(0));
        subscription = await reg.pushManager.subscribe({userVisibleOnly:true, applicationServerKey:bytes});
      }
      if (!live(attempt)) throw new Error('Session modifiée');
      pending.set(channel, {...attempt, endpoint:subscription.endpoint, memberId, associationId});
      return JSON.stringify(subscription.toJSON());
    },
    async confirm(endpoint, channel = 'forum') {
      return updateOwner(async () => {
        const current = pending.get(channel);
        if (!current || current.endpoint !== endpoint || !live(current)) throw new Error('Session modifiée');
        const cache = await caches.open(cacheName);
        const previous = await owner();
        const same = previous && previous.memberId === current.memberId &&
          previous.associationId === current.associationId && previous.endpoint === endpoint;
        const selected = new Set(same ? channels(previous) : []);
        selected.add(channel);
        if (!live(current)) throw new Error('Session modifiée');
        await cache.put(ownerUrl, new Response(JSON.stringify({
          memberId:current.memberId, associationId:current.associationId, endpoint, channels:[...selected]
        })));
        pending.delete(channel);
      });
    },
    async endpoint(memberId, associationId, channel) {
      if (!window.caches) return '';
      const current = await owner();
      return current?.memberId === memberId && current.associationId === associationId &&
        channels(current).includes(channel) ? current.endpoint : '';
    },
    async remove(memberId, associationId, channel, endpoint) {
      return updateOwner(async () => {
        const current = await owner();
        if (!current || current.endpoint !== endpoint || current.memberId !== memberId ||
            current.associationId !== associationId) return;
        const remaining = channels(current).filter(value => value !== channel);
        if (!remaining.length) { await detach(); return; }
        const cache = await caches.open(cacheName);
        await cache.put(ownerUrl, new Response(JSON.stringify({...current, channels:remaining})));
        const reg = await navigator.serviceWorker.getRegistration(scope);
        if (reg && new URL(reg.scope).pathname === scope && reg.getNotifications) {
          for (const note of await reg.getNotifications()) {
            if ((note.data?.cancellationId ? 'carpool' : 'forum') === channel) note.close();
          }
        }
      });
    },
    async detach() {
      binding = '';
      pending.clear();
      return await updateOwner(detach);
    }
  };
})();
