// Google Play store graphics for 주디 (com.kang88.carcar).
//
//   PLAYWRIGHT_DIR=<path to playwright> node docs/play-store/graphics/generate.cjs
//
// The icon and feature graphic use the launcher drawings written by
// assets/launcher/generate.cjs (ios/Shared/AppIcon.svg, assets/launcher/B2.svg).
// The phone screenshots need a web build of the app served at STORE_URL
// (default http://127.0.0.1:8765) with the local demo mode.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { pathToFileURL } = require('url');
const zlib = require('zlib');
const { chromium } = require(process.env.PLAYWRIGHT_DIR || 'playwright');

const OUT = __dirname;
const ROOT = path.resolve(OUT, '../../..');
const URL_APP = process.env.STORE_URL || 'http://127.0.0.1:8765';
const UA = 'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36';
const NAVY = '#142D50';
const BLUE = '#2457CE';
const MUTED = '#4A5A75';
const CREAM = '#F3F0E6';

const read = (file) => fs.readFileSync(path.join(ROOT, file), 'utf8');
const font = (weight, file) => `@font-face{font-family:'Noto Sans KR';font-weight:${weight};src:url('${pathToFileURL(path.join(ROOT, 'assets/fonts', file)).href}')}`;

// Renders an HTML fragment at an exact pixel size, using the bundled fonts.
async function render(browser, temp, body, width, height) {
  const file = path.join(temp, 'page.html');
  fs.writeFileSync(file, `<!doctype html><meta charset="utf-8"><style>${font(400, 'NotoSansKR-Regular.ttf')}${font(700, 'NotoSansKR-Bold.ttf')}html,body{margin:0;width:${width}px;height:${height}px;overflow:hidden}svg,img{display:block}</style><body>${body}</body>`);
  const page = await browser.newPage({ viewport: { width, height } });
  await page.goto(pathToFileURL(file).href);
  await page.evaluate(async () => {
    await Promise.all([document.fonts.load("400 32px 'Noto Sans KR'", '가'), document.fonts.load("700 32px 'Noto Sans KR'", '가B2')]);
    await document.fonts.ready;
    await Promise.all([...document.images].map((i) => i.decode()));
  });
  const png = await page.screenshot();
  await page.close();
  return png;
}

// Play asks for a 32-bit icon, but Chromium saves an opaque picture as RGB, so
// the pixels are written out again with their alpha channel.
async function toRgba(browser, png, size) {
  const page = await browser.newPage();
  const pixels = Buffer.from(await page.evaluate(async ([data, px]) => {
    const image = new Image();
    image.src = data;
    await image.decode();
    const context = Object.assign(document.createElement('canvas'), { width: px, height: px }).getContext('2d');
    context.drawImage(image, 0, 0);
    let binary = '';
    for (const byte of context.getImageData(0, 0, px, px).data) binary += String.fromCharCode(byte);
    return btoa(binary);
  }, [`data:image/png;base64,${png.toString('base64')}`, size]), 'base64');
  await page.close();
  const rows = Buffer.alloc((size * 4 + 1) * size); // each row starts with filter type 0
  for (let y = 0; y < size; y += 1) pixels.copy(rows, y * (size * 4 + 1) + 1, y * size * 4, (y + 1) * size * 4);
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data]);
    const out = Buffer.alloc(body.length + 8);
    out.writeUInt32BE(data.length, 0);
    body.copy(out, 4);
    out.writeUInt32BE(zlib.crc32(body), body.length + 4);
    return out;
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0);
  ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  return Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

const iconSvg = (size) => read('ios/Shared/AppIcon.svg').replace('width="1024" height="1024"', `width="${size}" height="${size}"`);

function featureGraphic() {
  // The B2 icon drawing without its plate: defs, bay lines, car and roof lettering.
  const source = read('assets/launcher/B2.svg');
  const defs = source.match(/<defs>[\s\S]*?<\/defs>/)[0];
  const art = source.match(/<g transform="translate\(512 520\) scale\(1\.07\)">([\s\S]*)<\/g>\s*<\/svg>/)[1];
  const text = (x, y, size, weight, fill, content, extra = '') =>
    `<text x="${x}" y="${y}" font-family="'Noto Sans KR'" font-size="${size}" font-weight="${weight}" fill="${fill}" ${extra}>${content}</text>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="500" viewBox="0 0 1024 500">
${defs}
<linearGradient id="ground" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FBFAF6"/><stop offset="1" stop-color="#EBE7DB"/></linearGradient>
<rect width="1024" height="500" fill="url(#ground)"/>
<g transform="translate(756 254) scale(0.52)">${art}</g>
${text(104, 222, 138, 700, NAVY, '주디', 'letter-spacing="-4"')}
${text(110, 305, 62, 700, BLUE, '주차 어디?', 'letter-spacing="-1.5"')}
<rect x="112" y="340" width="64" height="8" rx="4" fill="#F7B21A"/>
${text(110, 398, 33, 400, NAVY, '가족이 함께 보는 우리 차 자리', 'letter-spacing="-0.5"')}
</svg>`;
}

async function openDemo(browser) {
  // 360x640 at 3x is 1080x1920; the Android user agent makes Flutter lay out as Android.
  const context = await browser.newContext({
    viewport: { width: 360, height: 640 }, deviceScaleFactor: 3, userAgent: UA,
    isMobile: true, hasTouch: true, locale: 'ko-KR', timezoneId: 'Asia/Seoul',
  });
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(URL_APP);
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 60000 });
  // On mobile, Flutter turns semantics on only for a click at the placeholder's centre.
  await placeholder.evaluate((el) => {
    const r = el.getBoundingClientRect();
    el.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 }));
  });
  await page.getByRole('button', { name: /^(체험 시작하기|가입 없이 먼저 둘러보기|이어서 체험하기)$/ }).click();
  await page.getByRole('button', { name: '주차 기록하기' }).waitFor();
  return { context, page, errors };
}

async function screenshots(browser) {
  const { context, page, errors } = await openDemo(browser);
  const shots = new Map();
  const settle = async () => {
    // Park the pointer and let tooltips, ripples and transitions finish.
    await page.mouse.move(0, 0);
    await page.waitForTimeout(4500);
  };
  const shoot = async (name) => { await settle(); shots.set(name, await page.screenshot()); };
  const scroll = async (dy) => {
    await page.mouse.move(180, 320);
    // dy is in layout pixels. At 3x, Flutter web moves a ninth of the wheel delta.
    await page.mouse.wheel(0, dy * 9);
    await page.waitForTimeout(800);
  };
  const tab = async (name) => { await page.getByRole('tab', { name }).click(); await page.waitForTimeout(1200); };

  await shoot('phone-1-home.png');

  await page.getByRole('button', { name: '주차 기록하기' }).click();
  // Wait after every step: the sheet moves, and a tap during the move can land
  // on a neighbouring floor.
  await page.waitForTimeout(1500);
  await page.getByRole('button', { name: '층·구역으로 입력', exact: true }).click();
  await page.waitForTimeout(2500);
  const floor = page.getByRole('checkbox', { name: 'B2', exact: true });
  await floor.click();
  await page.waitForTimeout(1500);
  // Scroll with the wheel until zone and number are on screen, stopping while the
  // row above 지하 is still whole, so no text is sliced under the title. Tapping
  // something still off screen would land on another button.
  await scroll(205);
  const cutY = (await floor.boundingBox()).y;
  const zone = page.getByRole('checkbox', { name: 'C', exact: true });
  await zone.click();
  await page.waitForTimeout(1500);
  const number = page.getByRole('textbox', { name: '주차 번호 (선택)', exact: true });
  await number.click();
  await page.waitForTimeout(600); // the first keystroke is lost while focus moves
  await page.keyboard.type('24', { delay: 60 });
  await page.waitForTimeout(500);
  if ((await number.inputValue()) !== '24') throw new Error(`Number field holds ${await number.inputValue()}`);
  // Leave the field so that no caret or focus ring is half drawn.
  await number.evaluate((el) => el.blur());
  // Focusing the field scrolled the sheet to its end; go back to the clean cut.
  await scroll((await floor.boundingBox()).y - cutY);
  if (!(await floor.isChecked()) || !(await zone.isChecked())) throw new Error('B2 and C are not both selected');
  await shoot('phone-2-record.png');
  await page.getByRole('button', { name: '기록 창 닫기' }).click();
  await page.getByRole('button', { name: '나가기', exact: true }).click();
  await page.getByRole('tab', { name: '주차 이력' }).waitFor();

  await tab('주차 이력');
  await shoot('phone-3-history.png');

  await tab(/우리 가족/);
  await scroll(67);
  await shoot('phone-4-family.png');

  await tab('설정');
  await scroll(218);
  await shoot('phone-5-settings.png');

  await page.getByRole('button', { name: /^홈 화면 위젯/ }).click();
  await page.getByRole('button', { name: '닫기', exact: true }).first().waitFor();
  await shoot('phone-6-widget.png');

  await context.close();
  if (errors.length) throw new Error(`App errors: ${errors.join('; ')}`);
  return shots;
}

const CAPTIONS = {
  'phone-1-home.png': '마지막 주차 위치를 한눈에',
  'phone-2-record.png': '층·구역·번호를 눌러서 기록',
  'phone-3-history.png': '지난 주차 자리도 다시 확인',
  'phone-4-family.png': '초대한 가족만 함께 봐요',
  'phone-5-settings.png': '우리 주차장에 맞춘 설정',
  'phone-6-widget.png': '홈 화면 위젯으로 더 가깝게',
};

const captioned = (png, caption) => `<div style="width:1080px;height:1920px;background:${CREAM};position:relative;font-family:'Noto Sans KR'">
<div style="position:absolute;top:82px;width:100%;text-align:center;font-weight:700;font-size:68px;line-height:100px;letter-spacing:-2px;color:${NAVY};white-space:nowrap">${caption}</div>
<div style="position:absolute;top:204px;left:512px;width:56px;height:8px;border-radius:4px;background:#F7B21A"></div>
<img src="data:image/png;base64,${png.toString('base64')}" style="position:absolute;top:260px;left:90px;width:900px;height:1600px;border-radius:52px;box-shadow:0 0 0 2px #DDD8C9,0 24px 60px rgba(20,45,80,.18)">
</div>`;

// PNG header: width, height, bit depth and colour type (2 = RGB, 6 = RGBA).
const header = (png) => ({ width: png.readUInt32BE(16), height: png.readUInt32BE(20), depth: png[24], type: png[25] });

async function main() {
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'play-graphics-'));
  const browser = await chromium.launch();
  try {
    const files = new Map();
    const expected = new Map();
    const add = (name, png, width, height, type) => { files.set(name, png); expected.set(name, [width, height, 8, type]); };
    add('icon-512.png', await toRgba(browser, await render(browser, temp, iconSvg(512), 512, 512), 512), 512, 512, 6);
    add('feature-graphic-1024x500.png', await render(browser, temp, featureGraphic(), 1024, 500), 1024, 500, 2);
    for (const [name, png] of await screenshots(browser)) {
      add(name, png, 1080, 1920, 2);
      add(name.replace('phone-', 'captioned-'), await render(browser, temp, captioned(png, CAPTIONS[name]), 1080, 1920), 1080, 1920, 2);
    }
    for (const [name, png] of files) {
      const h = header(png);
      if ([h.width, h.height, h.depth, h.type].join() !== expected.get(name).join()) throw new Error(`${name}: unexpected PNG header ${JSON.stringify(h)}`);
      const limit = name === 'icon-512.png' ? 1024 * 1024 : name.startsWith('feature') ? 15 * 1024 * 1024 : 8 * 1024 * 1024;
      if (png.length > limit) throw new Error(`${name}: ${png.length} bytes is over ${limit}`);
    }
    for (const [name, png] of files) {
      fs.writeFileSync(path.join(OUT, name), png);
      const h = header(png);
      console.log(`${name}\t${h.width}x${h.height}\t${h.depth}-bit ${h.type === 6 ? 'RGBA' : 'RGB'} (colour type ${h.type})\t${png.length} bytes`);
    }
  } finally {
    await browser.close();
    fs.rmSync(temp, { recursive: true, force: true });
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
