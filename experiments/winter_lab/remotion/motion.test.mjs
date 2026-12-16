import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {position, lightAlpha} from './motion.mjs';
const scene = JSON.parse(readFileSync(new URL('../assets/winter.json', import.meta.url)));
test('every particle closes at 20 seconds with continuous horizontal velocity', () => {
  for (const p of scene.snow) {
    const a = position(p, 0, scene), b = position(p, scene.seconds, scene);
    assert.ok(Math.abs(a.x - b.x) < 1e-8);
    assert.ok(Math.abs(a.y - b.y) < 1e-8);
    const before = position(p, scene.seconds - 0.001, scene);
    const after = position(p, 0.001, scene);
    assert.ok(Math.abs((b.x - before.x) - (after.x - a.x)) < 1e-5);
  }
  assert.equal(lightAlpha(0), lightAlpha(20));
});
test('canvas primitives and expected workload remain bounded', () => {
  assert.equal(scene.snow.length, 160);
  assert.equal(scene.fps * scene.seconds, 600);
  assert.ok(scene.shapes.every(s => ['circle', 'rect', 'polygon'].includes(s.kind)));
});
