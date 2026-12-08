const assert = require('node:assert/strict');
const fs = require('node:fs');
const test = require('node:test');
const vm = require('node:vm');

const html = fs.readFileSync(require.resolve('../../web/index.html'), 'utf8');
const [, script] = html.match(/<script>([\s\S]*?)<\/script>/);

function manifestLinks(userAgent) {
  const links = [];
  vm.runInNewContext(script, {
    navigator: { userAgent },
    document: {
      createElement(tag) {
        assert.equal(tag, 'link');
        return {};
      },
      head: { appendChild: (element) => links.push(element) },
    },
  });
  return links;
}

test('Firefox Android offers a regular home-screen shortcut', () => {
  const links = manifestLinks('Mozilla/5.0 (Android 16; Mobile; rv:161.0) Gecko/161.0 Firefox/161.0');
  assert.deepEqual(links, [{ rel: 'manifest', href: 'manifest-firefox-android.json' }]);
  const firefox = require('../../web/manifest-firefox-android.json');
  const standalone = require('../../web/manifest.json');
  assert.equal(firefox.display, 'browser');
  assert.equal(firefox.start_url, standalone.start_url);
  assert.equal(firefox.name, standalone.name);
  assert.equal(firefox.short_name, standalone.short_name);
  assert.deepEqual(firefox.icons, standalone.icons.filter((icon) => !icon.purpose));
});

test('other platforms still receive the standalone manifest', () => {
  assert.equal(require('../../web/manifest.json').display, 'standalone');
  for (const userAgent of [
    'Mozilla/5.0 (Android 16) Chrome/141.0 Mobile Safari/537.36',
    'Mozilla/5.0 (iPhone) Version/26.0 Mobile Safari/604.1',
    'Mozilla/5.0 (Macintosh; rv:161.0) Gecko/20100101 Firefox/161.0',
  ]) {
    assert.deepEqual(manifestLinks(userAgent), [{ rel: 'manifest', href: 'manifest.json' }]);
  }
});
