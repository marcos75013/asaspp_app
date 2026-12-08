const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const {randomUUID} = require('node:crypto');

function browser({installed=true, permission='granted'} = {}) {
  const cache = new Map();
  let subscription, registrations=0, prompts=0, closed=0, generation;
  const endpoint='https://web.push.apple.com/test';
  const reg = {
    scope:'https://club.test/talk-push/', active:{},
    async getNotifications(){return [{close(){closed++;}}];},
    pushManager:{
      async getSubscription(){return subscription;},
      async subscribe(options) {
        assert.equal(options.userVisibleOnly,true);
        subscription={
          endpoint, async unsubscribe(){subscription=null;return true;},
          toJSON(){return {endpoint,keys:{p256dh:'p',auth:'a'}};}
        };
        return subscription;
      }
    }
  };
  const env = {
    isSecureContext:true,
    caches:{async open(name){assert.equal(name,'multiasso-talk-push-v1');return {
      match:key=> cache.get(key)?.clone(), put:(key,value)=>cache.set(key,value), delete:key=>cache.delete(key)
    };}},
    localStorage:{getItem:()=>generation,setItem:(_,v)=>{generation=v;}},
    crypto:{randomUUID},URL,Response,atob,Uint8Array,PushManager:{},
    Notification:{permission:permission==='denied'?'denied':'default',requestPermission(){prompts++;return Promise.resolve(permission);}},
    matchMedia:()=>({matches:installed}), navigator:{
      userAgent:'iPhone',standalone:installed,serviceWorker:{
        async register(url,options){registrations++;assert.equal(url,'/talk-push/sw.js');assert.equal(options.scope,'/talk-push/');return reg;},
        async getRegistration(){return reg;}
      }
    }
  };
  env.window=env;
  vm.runInNewContext(fs.readFileSync(require.resolve('../../web/talk_push.js'),'utf8'),env);
  return {api:env.multiAssoTalkPush,endpoint,cache,counts:()=>({registrations,prompts,closed})};
}

test('iPhone Safari tab supplies install guidance without prompting',async()=>{
  const b=browser({installed:false});
  assert.equal(await b.api.prepare(2,4),'install');
  assert.deepEqual(b.counts(),{registrations:0,prompts:0,closed:0});
});
test('permission on tap, delivery only after server acknowledgement, tenant switch clears binding',async()=>{
  const b=browser();
  assert.equal(await b.api.prepare(2,4),'ready');
  const tap=b.api.subscribe('AQID',2,4);
  assert.equal(b.counts().prompts,1); // before yielding to the event loop
  assert.equal(JSON.parse(await tap).endpoint,b.endpoint);
  assert.equal(b.cache.size,0);
  await b.api.confirm(b.endpoint);
  assert.equal(await b.api.prepare(2,4),'enabled');
  await b.api.bind(2,7);
  assert.equal(b.cache.size,0);
  assert.equal(await b.api.prepare(2,7),'ready');
});
test('logout during enrollment cannot revive an expired session',async()=>{
  const b=browser();
  await b.api.prepare(2,4);
  await b.api.subscribe('AQID',2,4);
  await b.api.detach();
  await assert.rejects(b.api.confirm(b.endpoint));
  assert.equal(b.cache.size,0);
});
test('same club new account revokes previous device binding',async()=>{
  const b=browser();
  await b.api.prepare(2,4);
  await b.api.subscribe('AQID',2,4);
  await b.api.confirm(b.endpoint);
  await b.api.bind(9,4);
  assert.equal(await b.api.prepare(9,4),'ready');
  assert.equal(b.cache.size,0);
});

test('les consentements forum et covoiturage sont indépendants sur le même appareil',async()=>{
  const b=browser();
  await b.api.prepare(2,4,'carpool');
  await b.api.subscribe('AQID',2,4,'carpool');
  await b.api.confirm(b.endpoint,'carpool');
  assert.equal(await b.api.prepare(2,4),'ready');
  assert.equal(await b.api.prepare(2,4,'carpool'),'enabled');
  await b.api.subscribe('AQID',2,4);
  await b.api.confirm(b.endpoint);
  await b.api.remove(2,4,'carpool',b.endpoint);
  assert.equal(await b.api.prepare(2,4),'enabled');
  assert.equal(await b.api.prepare(2,4,'carpool'),'ready');
  await b.api.remove(2,4,'forum',b.endpoint);
  assert.equal(b.cache.size,0);
});
