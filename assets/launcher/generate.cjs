// Launcher icon "선 사이": a car between two bay lines, the floor on its roof.
// Regenerates every iOS, Android, web and in-app raster plus the SVG sources:
//
//   PLAYWRIGHT_DIR=<path to playwright> node assets/launcher/generate.cjs
//
// Lettering is assets/fonts/NotoSansKR-Bold.ttf, so any machine draws the same
// icons. Nothing is written until every icon has rendered and passed its checks;
// manifest.json then records each PNG's SHA-256 for
// ios/Runner/LauncherIconSources/check.py. The legacy colour sets (AppIconBlack ... AppIconWhite) are not touched.
const { createHash } = require('crypto');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { pathToFileURL } = require('url');

const ROOT = path.resolve(__dirname, '../..');
const FONT_FILE = path.join(ROOT, 'assets/fonts/NotoSansKR-Bold.ttf');
const CAP = 0.733; // Noto Sans KR cap height per em
const FLOORS = ['F1', 'F2', 'F3', 'F4', 'F5', 'B1', 'B2', 'B3', 'B4', 'B5', 'B6'];

const SIZE = 288;
const TRACKING = -10;

// Where each label starts so that its ink, not its advance width, is centred on
// the roof. Filled from the font by measureInk before anything is drawn.
const startX = {};
async function measureInk(page) {
  Object.assign(startX, await page.evaluate(([labels, size, tracking]) => {
    // Painted pixels at four times the size; measureText only gives rough bounds.
    const zoom = 4;
    const canvas = document.createElement('canvas');
    canvas.width = 2 * size * zoom;
    canvas.height = 1.5 * size * zoom;
    const context = canvas.getContext('2d', { willReadFrequently: true });
    context.font = `700 ${size * zoom}px 'Noto Sans KR'`;
    context.letterSpacing = `${tracking * zoom}px`;
    return Object.fromEntries(labels.map((label) => {
      context.clearRect(0, 0, canvas.width, canvas.height);
      context.fillText(label, 0, size * zoom);
      const { data } = context.getImageData(0, 0, canvas.width, canvas.height);
      let left = canvas.width;
      let right = 0;
      for (let i = 3; i < data.length; i += 4) {
        if (data[i] < 128) continue;
        const x = ((i - 3) / 4) % canvas.width;
        left = Math.min(left, x);
        right = Math.max(right, x + 1);
      }
      // A blank or implausible measurement must stop the run before anything is written.
      const ink = (right - left) / zoom;
      if (!(ink > 0.5 * size && ink < 1.7 * size)) {
        throw new Error(`${label}: lettering ink measured ${ink} wide; expected about one em (${size})`);
      }
      return [label, Number((-(left + right) / 2 / zoom).toFixed(1))];
    }));
  }, [FLOORS, SIZE, TRACKING]));
}

function text(label, cy, fill) {
  const baseline = cy + (SIZE * CAP) / 2;
  return `<text x="${startX[label]}" y="${baseline.toFixed(1)}" font-family="'Noto Sans KR', sans-serif" font-weight="700" font-size="${SIZE}" letter-spacing="${TRACKING}" fill="${fill}">${label}</text>`;
}
const grad = (id, [from, to], attrs) =>
  `<linearGradient id="${id}" ${attrs}><stop offset="0" stop-color="${from}"/><stop offset="1" stop-color="${to}"/></linearGradient>`;

// The car, drawn around (0,0): 440 wide (plus mirrors), 780 long, nose up.
// `glass` and `lamp` are fills.
function car({ body, glass, lamp }) {
  const pane = (d) => `<path d="${d}" fill="${glass}" stroke="${glass}" stroke-width="40" stroke-linejoin="round"/>`;
  return `
<rect x="-262" y="-196" width="70" height="38" rx="19" fill="${body}"/>
<rect x="192" y="-196" width="70" height="38" rx="19" fill="${body}"/>
<path d="M-84,-390 H84 a136,136 0 0 1 136,136 V280 a110,110 0 0 1 -110,110 H-110 a110,110 0 0 1 -110,-110 V-254 a136,136 0 0 1 136,-136 Z" fill="${body}"/>
${pane('M-150,-192 Q0,-250 150,-192 L122,-96 Q0,-120 -122,-96 Z')}
${pane('M-112,272 Q0,286 112,272 L130,306 Q0,328 -130,306 Z')}
<rect x="-40" y="-12" width="80" height="24" rx="12" fill="${lamp}" transform="translate(-134 -344) rotate(-28)"/>
<rect x="-40" y="-12" width="80" height="24" rx="12" fill="${lamp}" transform="translate(134 -344) rotate(28)"/>`;
}

// The round layout has shorter, closer lines, so the car can be larger in a circle.
const lines = (round) => `d="${round ? 'M-340,-300 V292 M340,-300 V292' : 'M-350,-372 V352 M350,-372 V352'}" fill="none" stroke-width="56" stroke-linecap="round"`;
const mark = (label, fill) => (label ? text(label, 86, fill) : '');

function lightArt(label, round) {
  const shadow = '<rect x="-220" y="-340" width="440" height="790" rx="136" fill="#1B3A68" opacity="0.26" filter="url(#blur)"/>';
  return `<path ${lines(round)} stroke="#F7B21A"/>${shadow}${car({ body: 'url(#car)', glass: 'url(#glass)', lamp: '#FFD86B' })}${mark(label, '#FFFFFF')}`;
}

// One colour. Glass, lamps and lettering are holes, because Android themed
// icons keep only the alpha channel. The bay lines are a half-strength tone.
function monoArt(label, round) {
  return `<mask id="holes" maskUnits="userSpaceOnUse" x="-512" y="-512" width="1024" height="1024">${car({ body: '#FFFFFF', glass: '#000000', lamp: '#000000' })}${mark(label, '#000000')}</mask>
<path ${lines(round)} stroke="#FFFFFF" opacity="0.5"/><rect x="-512" y="-512" width="1024" height="1024" fill="#FFFFFF" mask="url(#holes)"/>`;
}

// `round` is the smaller layout for round masks. `layer` drops the plate and
// maps the art to the 72dp viewport of Android's 108dp adaptive canvas. `scale`
// overrides the size of the car.
function icon(label, { round = false, layer = false, mono = false, scale = round ? 0.9 : 1.07 } = {}) {
  const k = scale * (layer ? 2 / 3 : 1);
  const defs = [
    grad('plate', ['#FBFAF6', '#E9E5D8'], 'x1="0" y1="0" x2="0" y2="1"'),
    grad('car', ['#3D76F5', '#1C47B6'], 'gradientUnits="userSpaceOnUse" x1="-240" y1="-390" x2="240" y2="390"'),
    grad('glass', ['#1B3A68', '#0D1F3A'], 'gradientUnits="userSpaceOnUse" x1="-160" y1="-240" x2="160" y2="340"'),
    '<filter id="blur" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="26"/></filter>',
  ].join('\n');
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
<!-- Generated by assets/launcher/generate.cjs. Lettering needs assets/fonts/NotoSansKR-Bold.ttf. -->
<defs>
${defs}
</defs>
${layer ? '' : '<rect width="1024" height="1024" fill="url(#plate)"/>'}
<g transform="translate(512 ${round ? 512 : 520}) scale(${k})">${mono ? monoArt(label, round) : lightArt(label, round)}</g>
</svg>
`;
}

function outputs() {
  const files = [];
  const add = (file, size, source, alpha = false) => files.push({ file, size, source, alpha });
  for (const label of [null, ...FLOORS]) {
    const full = icon(label);
    const set = `ios/Runner/Assets.xcassets/AppIcon${label ? `Floor${label}` : ''}.appiconset`;
    const contents = JSON.parse(fs.readFileSync(path.join(ROOT, set, 'Contents.json'), 'utf8'));
    const sizes = new Map(contents.images.map((i) => [i.filename, Math.round(parseFloat(i.size) * parseInt(i.scale, 10))]));
    for (const [name, size] of sizes) add(`${set}/${name}`, size, full);
    const name = `ic_launcher${label ? `_floor_${label.toLowerCase()}` : ''}`;
    for (const [density, scale] of Object.entries({ mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 })) {
      const base = `android/app/src/main/res/mipmap-${density}/${name}`;
      add(`${base}.png`, 48 * scale, full);
      add(`${base}_foreground.png`, 108 * scale, icon(label, { round: true, layer: true }), true);
      add(`${base}_monochrome.png`, 108 * scale, icon(label, { round: true, layer: true, mono: true }), true);
    }
  }
  add('web/favicon.png', 32, icon(null));
  add('assets/brand/parking-mark.png', 192, icon(null));
  // Web maskable icons may be cut to a circle of radius 40%: 0.8 ends the bay
  // lines at 38%.
  for (const size of [192, 512]) {
    add(`web/icons/Icon-${size}.png`, size, icon(null));
    add(`web/icons/Icon-maskable-${size}.png`, size, icon(null, { round: true, scale: 0.8 }));
  }
  return files;
}

async function main() {
  const { chromium } = require(process.env.PLAYWRIGHT_DIR || 'playwright');
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'launcher-'));
  const browser = await chromium.launch();
  try {
    // A file: page, because about:blank may not load a file: font.
    const html = path.join(temp, 'index.html');
    fs.writeFileSync(html, `<!doctype html><meta charset="utf-8"><style>@font-face{font-family:'Noto Sans KR';font-weight:700;src:url('${pathToFileURL(FONT_FILE).href}')}body{margin:0;background:transparent}svg{display:block}</style><body></body>`);
    const page = await browser.newPage({ viewport: { width: 1024, height: 1024 } });
    await page.goto(pathToFileURL(html).href);
    const loaded = await page.evaluate(async () => (await document.fonts.load("700 288px 'Noto Sans KR'", 'B4')).length);
    if (loaded !== 1) throw new Error(`Could not load ${FONT_FILE}`);
    await measureInk(page);
    const files = outputs();
    const ready = new Map();
    for (const { file, size, source, alpha } of files) {
      const width = await page.evaluate(([body, px]) => {
        document.body.innerHTML = body;
        const svg = document.querySelector('svg');
        const label = svg.querySelector('g > text');
        const measured = label ? label.getBBox().width : 0;
        svg.setAttribute('width', px);
        svg.setAttribute('height', px);
        return measured;
      }, [source, size]);
      if (width > 400) throw new Error(`${file}: lettering is wider than the roof (${width})`);
      const png = await page.screenshot({ clip: { x: 0, y: 0, width: size, height: size }, omitBackground: alpha });
      const header = [png.readUInt32BE(16), png.readUInt32BE(20), png[24], png[25]].join();
      if (header !== [size, size, 8, alpha ? 6 : 2].join()) throw new Error(`${file}: unexpected PNG header ${header}`);
      ready.set(file, png);
    }
    const hashes = [...ready].map(([file, png]) => [file, createHash('sha256').update(png).digest('hex')]);
    const manifest = Object.fromEntries(hashes.sort(([a], [b]) => (a < b ? -1 : 1)));
    for (const label of FLOORS) ready.set(`assets/launcher/${label}.svg`, icon(label));
    ready.set('ios/Shared/AppIcon.svg', icon(null));
    ready.set('lib/shared/roof_lettering.g.dart', `// Generated by assets/launcher/generate.cjs. Do not edit.

/// Where each floor label starts, from the middle of the car, so that its ink is
/// centred on the roof at size ${SIZE} with letter spacing ${TRACKING}.
const roofLetteringStart = <String, double>{
${FLOORS.map((label) => `  '${label}': ${startX[label].toFixed(1)},\n`).join('')}};
`);
    // Last, so an interrupted run leaves a mismatch that check.py reports.
    ready.set('assets/launcher/manifest.json', `${JSON.stringify(manifest, null, 2)}\n`);
    for (const [file, content] of ready) fs.writeFileSync(path.join(ROOT, file), content);
    console.log(`${files.length} PNG and ${FLOORS.length + 1} SVG files, roof_lettering.g.dart and manifest.json written`);
  } finally {
    await browser.close();
    fs.rmSync(temp, { recursive: true, force: true });
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
