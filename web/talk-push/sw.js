// This worker is registered under /talk-push/ so it can coexist with Flutter's web cache.
const ownerUrl = new URL('/talk-push/owner', self.location.origin).href;

async function isCurrentSubscriber(data) {
  const [cache, subscription] = await Promise.all([
    caches.open('multiasso-talk-push-v1'),
    self.registration.pushManager.getSubscription(),
  ]);
  const entry = await cache.match(ownerUrl);
  if (!entry || !subscription) return false;
  const owner = await entry.json();
  return owner.memberId === data.memberId &&
    owner.associationId === data.associationId &&
    owner.endpoint === subscription.endpoint &&
    (owner.channels || ['forum']).includes(data.cancellationId ? 'carpool' : 'forum');
}

function validAlert(data) {
  if (!data) return false;
  const fields = ['memberId', 'associationId', ...(data.cancellationId != null ? ['cancellationId'] : ['topicId','replyId'])];
  return fields
    .every(key => Number.isSafeInteger(data[key]) && data[key] > 0);
}

self.addEventListener('push', event => {
  event.waitUntil((async () => {
    if (!event.data) return;
    const data = event.data.json();
    if (!validAlert(data) || !await isCurrentSubscriber(data)) return;
    await self.registration.showNotification('MultiAsso', {
      body: data.cancellationId ? 'Un trajet que tu avais réservé a été annulé.' : 'Une discussion que tu suis a reçu une réponse.',
      icon: '/icons/Icon-192.png',
      tag: data.cancellationId ? 'carpool-' + data.associationId + '-' + data.cancellationId :
        'talk-' + data.associationId + '-' + data.replyId,
      data,
    });
  })());
});

self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil((async () => {
    const data = event.notification.data;
    if (!validAlert(data) || !await isCurrentSubscriber(data)) return;
    const query = new URLSearchParams(data.cancellationId ? {
      carpoolCancellation: data.cancellationId, club: data.associationId, member: data.memberId,
    } : {
      talk: data.topicId, reply: data.replyId, club: data.associationId, member: data.memberId,
    });
    const target = new URL('/#/home?' + query, self.location.origin).href;
    await self.clients.openWindow(target);
  })());
});
