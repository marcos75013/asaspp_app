const assert = require('node:assert/strict');
const fs = require('node:fs');
const test = require('node:test');
const vm = require('node:vm');

function setup({ userAgent = 'Android', standalone = true, supported = true } = {}) {
  const window = new EventTarget();
  let watcher;
  if (supported) {
    window.CloseWatcher = class extends EventTarget {
      constructor() {
        super();
        watcher = this;
      }

      destroy() {
        watcher = null;
      }
    };
  }
  vm.runInNewContext(
    fs.readFileSync(require.resolve('../../web/android_back.js'), 'utf8'),
    { window, navigator: { userAgent }, matchMedia: () => ({ matches: standalone }) },
  );
  return {
    watch: window.multiAssoWatchAndroidBack,
    touch: () => window.dispatchEvent(new Event('pointerup')),
    pressBack() {
      if (!watcher) return false;
      const active = watcher;
      active.destroy();
      active.dispatchEvent(new Event('close'));
      return true;
    },
  };
}

test('internal back presses stay in the app, and a second back at the root can exit', () => {
  const browser = setup();
  const screens = ['home', 'agenda', 'event'];
  const dispose = browser.watch(() => {
    if (screens.length === 1) return false;
    screens.pop();
    return true;
  });
  assert.equal(browser.pressBack(), true);
  assert.deepEqual(screens, ['home', 'agenda']);
  assert.equal(browser.pressBack(), true);
  assert.deepEqual(screens, ['home']);
  assert.equal(browser.pressBack(), true);
  assert.equal(browser.pressBack(), false);
  browser.touch();
  assert.equal(browser.pressBack(), true);
  dispose();
  browser.touch();
  assert.equal(browser.pressBack(), false);
});

test('a back press at cold launch stays inside the installed app once', () => {
  const browser = setup();
  browser.watch(() => false);
  assert.equal(browser.pressBack(), true);
  assert.equal(browser.pressBack(), false);
});

test('regular tabs, iOS and browsers without CloseWatcher keep their own behavior', () => {
  for (const options of [{ standalone: false }, { userAgent: 'iPhone' }, { supported: false }]) {
    const browser = setup(options);
    assert.equal(browser.watch(() => assert.fail('Unexpected back callback')), null);
    assert.equal(browser.pressBack(), false);
  }
});
