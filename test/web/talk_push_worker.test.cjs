const { test } = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');

function worker() {
  const base = 'https://multiasso.example';
  const handlers = {};
  const payload = { topicId: 12, associationId: 34, memberId: 56, replyId: 78 };
  const device = { endpoint: 'https://web.push.apple.com/example' };
  const state = { owner: { memberId: 56, associationId: 34, ...device } };
  const events = { shown: [], opened: [] };
  const mock = {
    location: { origin: base },
    addEventListener: (type, fn) => { handlers[type] = fn; },
    registration: {
      pushManager: { getSubscription: async () => device },
      showNotification: (...args) => events.shown.push(args)
    },
    clients: { openWindow: (url) => events.opened.push(url) },
  };
  const caches = { open: async () => ({ match: async () =>
    state.owner && { json: async () => state.owner } }) };
  vm.runInNewContext(fs.readFileSync(path.join(__dirname, '../../web/talk-push/sw.js'), 'utf8'),
    { self: mock, URL, URLSearchParams, caches });
  async function dispatch(type, data) {
    let work;
    handlers[type]({ data: { json: () => data }, notification: { data, close() {} },
      waitUntil(promise) { work = promise; } });
    await work;
  }
  return { payload, events, state, dispatch };
}

test('la notification ouvre la réponse du club et du membre destinataires', async () => {
  const w = worker();
  await w.dispatch('push', w.payload);
  assert.equal(w.events.shown.length, 1);
  await w.dispatch('notificationclick', w.events.shown[0][1].data);
  assert.equal(w.events.opened[0], 'https://multiasso.example/#/home?talk=12&reply=78&club=34&member=56');
});

test('un ancien compte, club ou abonnement ne reçoit pas les alertes', async () => {
  for (const owner of [null, { memberId: 9 }, { associationId: 9 }, { endpoint: 'nouveau' }]) {
    const w = worker();
    w.state.owner = owner && { ...w.state.owner, ...owner };
    await w.dispatch('push', w.payload);
    await w.dispatch('notificationclick', w.payload);
    assert.equal(w.events.shown.length + w.events.opened.length, 0);
  }
});

test('une annulation ouvre la cloche seulement après consentement spécifique sur cet appareil', async () => {
  const w = worker();
  const data = {memberId:56, associationId:34, cancellationId:91};
  await w.dispatch('push', data);
  assert.equal(w.events.shown.length, 0);
  w.state.owner.channels = ['carpool'];
  await w.dispatch('push', w.payload);
  assert.equal(w.events.shown.length, 0);
  await w.dispatch('push', data);
  assert.equal(w.events.shown.length, 1);
  assert.match(w.events.shown[0][1].body, /annulé/);
  await w.dispatch('notificationclick', data);
  assert.equal(w.events.opened[0], 'https://multiasso.example/#/home?carpoolCancellation=91&club=34&member=56');
  await w.dispatch('notificationclick', {...data,memberId:77});
  assert.equal(w.events.opened.length, 1);
});
