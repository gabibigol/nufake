// Gera AppIcon.png 1024x1024 do NuFake (roda no runner do GitHub Actions; pngjs instalado no workflow).
const fs = require('fs');
const { PNG } = require('pngjs');

const S = 1024;
const roxo = [0x82, 0x0a, 0xd1, 255];
const branco = [255, 255, 255, 255];
const img = new PNG({ width: S, height: S });
for (let y = 0; y < S; y++) {
  for (let x = 0; x < S; x++) {
    const i = (S * y + x) << 2;
    img.data[i] = roxo[0]; img.data[i + 1] = roxo[1]; img.data[i + 2] = roxo[2]; img.data[i + 3] = 255;
  }
}

const N = [
  [1, 0, 0, 0, 1],
  [1, 1, 0, 0, 1],
  [1, 1, 1, 0, 1],
  [1, 0, 1, 0, 1],
  [1, 0, 0, 1, 1],
  [1, 0, 0, 1, 1],
  [1, 0, 0, 0, 1]
];
const U = [
  [1, 0, 0, 0, 1],
  [1, 0, 0, 0, 1],
  [1, 0, 0, 0, 1],
  [1, 0, 0, 0, 1],
  [1, 0, 0, 0, 1],
  [1, 0, 0, 0, 1],
  [0, 1, 1, 1, 0]
];

const scale = 84;
const gap = scale;
const larguraTotal = (5 + 1 + 5) * scale + gap;
const startX = Math.floor((S - larguraTotal) / 2);
const startY = Math.floor((S - 7 * scale) / 2);

function paint(glyph, ox) {
  for (let gy = 0; gy < 7; gy++) {
    for (let gx = 0; gx < 5; gx++) {
      if (!glyph[gy][gx]) continue;
      for (let py = 0; py < scale; py++) {
        for (let px = 0; px < scale; px++) {
          const x = ox + gx * scale + px;
          const y = startY + gy * scale + py;
          if (x < 0 || y < 0 || x >= S || y >= S) continue;
          const i = (S * y + x) << 2;
          img.data[i] = branco[0]; img.data[i + 1] = branco[1]; img.data[i + 2] = branco[2]; img.data[i + 3] = 255;
        }
      }
    }
  }
}
paint(N, startX);
paint(U, startX + 6 * scale);

const out = 'NuFake/Assets.xcassets/AppIcon.appiconset/AppIcon.png';
fs.mkdirSync('NuFake/Assets.xcassets/AppIcon.appiconset', { recursive: true });
fs.writeFileSync(out, PNG.sync.write(img));
console.log('icon ok:', out);