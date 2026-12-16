import {mkdirSync, writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {position, lightAlpha} from './motion.mjs';

const shapes = [];
const polygon = (color, points) => shapes.push({kind: 'polygon', color, points});
const rect = (color, x, y, w, h) => shapes.push({kind: 'rect', color, x, y, w, h});
const circle = (color, x, y, r) => shapes.push({kind: 'circle', color, x, y, r});
circle('#cce8ec', 1510, 170, 62);
for (let i = 0; i < 38; i++) circle('#b3d2e0', (i * 193 + 71) % 1920, (i * 67 + 31) % 390, 1 + i % 3);
polygon('#344f6b', [[0, 650], [280, 260], [530, 560], [820, 190], [1170, 610], [1480, 330], [1920, 650], [1920, 1080], [0, 1080]]);
polygon('#b7d2df', [[280, 260], [196, 377], [273, 346], [319, 375], [347, 340]]);
polygon('#d5e9ed', [[820, 190], [699, 357], [804, 311], [865, 360], [914, 303]]);
polygon('#b7d2df', [[1480, 330], [1389, 422], [1462, 394], [1539, 421]]);
polygon('#52778b', [[0, 727], [340, 600], [690, 740], [1130, 600], [1530, 700], [1920, 570], [1920, 1080], [0, 1080]]);
polygon('#b9d9e3', [[0, 850], [390, 760], [800, 805], [1210, 745], [1620, 780], [1920, 730], [1920, 1080], [0, 1080]]);
const tree = (x, y, s) => {
  rect('#243f50', x - 10 * s, y - 10 * s, 20 * s, 30 * s);
  for (let j = 0; j < 3; j++) {
    const top = y - (240 - j * 62) * s;
    const width = (55 + j * 29) * s;
    polygon('#1f4a59', [[x, top], [x - width, top + 120 * s], [x + width, top + 120 * s]]);
    polygon('#d7ebee', [[x, top], [x - width * 0.62, top + 74 * s], [x + width * 0.62, top + 74 * s]]);
  }
};
for (let i = 0; i < 16; i++) tree(70 + i * 119, 769 + i % 3 * 24, 0.40 + i % 4 * 0.09);
rect('#765451', 1340, 694, 285, 159);
rect('#9d7463', 1361, 710, 243, 143);
rect('#674949', 1539, 608, 34, 85);
polygon('#3c3b49', [[1300, 708], [1482, 580], [1663, 708]]);
polygon('#eef6f4', [[1300, 708], [1482, 580], [1663, 708], [1645, 716], [1482, 608], [1316, 720]]);
rect('#4e3e40', 1459, 758, 46, 95);
rect('#f5c775', 1383, 742, 43, 49);
rect('#f5c775', 1542, 742, 43, 49);
rect('#604e4b', 1402, 742, 5, 49);
rect('#604e4b', 1561, 742, 5, 49);
polygon('#e1f0f1', [[0, 972], [360, 880], [880, 961], [1320, 889], [1920, 965], [1920, 1080], [0, 1080]]);
tree(152, 1045, 1.72);
tree(1810, 1032, 1.58);
const lights = Array.from({length: 11}, (_, i) => ({x: 1360 + i * 24, y: 718, r: 4}));
const snow = Array.from({length: 160}, (_, i) => ({
  x: (i * 137 + 43) % 1920,
  y: (i * 211 + 59) % 1104,
  r: 1.5 + i % 4,
  cycles: 1 + i % 3,
  drift: 12 + i % 5 * 9,
  phase: i * 0.61803398875 % 1,
}));
const scene = {version: 1, width: 1920, height: 1080, fps: 30, seconds: 20,
  sky: ['#101e39', '#46677e'], shapes, lights, snow};
const checkpoints = [0, 5.25, 19 + 29 / 30, 20].map(seconds => ({
  seconds, alpha: lightAlpha(seconds), positions: snow.slice(0, 4).map(p => position(p, seconds, scene)),
}));
const assets = fileURLToPath(new URL('../assets/', import.meta.url));
mkdirSync(assets, {recursive: true});
writeFileSync(`${assets}/winter.json`, `${JSON.stringify({...scene, checkpoints}, null, 2)}\n`);
