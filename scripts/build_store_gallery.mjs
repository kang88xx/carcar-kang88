import {createHash} from 'node:crypto';
import {mkdir, readFile, writeFile} from 'node:fs/promises';
import {basename, resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {loadUpdateMedia} from './app_store_update.mjs';

export const scenes = [
  {id: '01-home', headline: '우리 차,\n어디에 뒀더라?', caption: '마지막에 저장한 위치와 기록한 사람을 확인하세요.', icon: 'AppIcon'},
  {id: '02-parking-entry', headline: '표지판을 찍거나,\n위치를 한 줄로.', caption: '사진에서 읽은 글자를 확인하고 고쳐서 저장할 수 있어요.'},
  {id: '03-widget', headline: '위젯에서 확인하고\n바로 촬영하세요.', caption: '홈 화면에 위젯을 추가하세요. 설정에서 층수 아이콘을 켜면 지원하는 층도 표시돼요.', icon: 'AppIconFloorB2'},
  {id: '04-history', headline: '지난 주차 위치도\n다시 찾아보세요.', caption: '기둥 번호나 위치 문구로 기록을 검색할 수 있어요.'},
  {id: '05-family', headline: '같이 쓰는 차,\n가족과 위치 공유.', caption: '가족을 초대하면 같은 차의 마지막 주차 위치를 함께 볼 수 있어요.'},
];
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const imageURI = (bytes, type) => 'data:image/' + type + ';base64,' + bytes.toString('base64');

export async function verifiedFile(root, entry) {
  if (!entry || typeof entry.file !== 'string' || entry.file !== basename(entry.file) ||
      !/^[\w-]+\.jpg$/.test(entry.file)) throw Error('Invalid source path');
  const bytes = await readFile(resolve(root, entry.file));
  if (hash(bytes) !== entry.sha256) throw Error('Source hash mismatch: ' + entry.file);
  return bytes;
}

function poster(scene, shot, icon, widget, width, height) {
  const ipad = width > 1500;
  const ink = '#102444', blue = '#215bd4';
  const dark = scene.id === '01-home' || scene.id === '03-widget';
  const w = (fraction) => Math.round(width * fraction) + 'px';
  return `<!doctype html><html lang="ko"><meta charset="utf-8"><style>
    *{box-sizing:border-box}
    body{margin:0;width:${width}px;height:${height}px;display:flex;flex-direction:column;overflow:hidden;
      background:${dark ? ink : '#f2f5fb'};color:${dark ? '#fff' : ink};font-family:'Apple SD Gothic Neo',-apple-system,sans-serif}
    header{position:relative;flex:none;padding:${w(ipad ? .039 : .075)} ${w(.076)} ${w(ipad ? .028 : .043)}}
    .brand{display:flex;align-items:center;gap:${w(.011)};font-size:${w(ipad ? .022 : .033)};font-weight:750;
      color:${dark ? '#b2cbff' : blue}}
    .brand:before{content:'';display:block;width:${w(.028)};height:${w(.012)};background:${dark ? '#ffd45a' : blue}}
    h1{font-size:${w(ipad ? .055 : .080)};line-height:1.12;letter-spacing:-.052em;white-space:pre-line;
      margin:${w(.018)} 0 ${w(.017)};word-break:keep-all;font-weight:800}
    p{max-width:90%;font-size:${w(ipad ? .021 : .034)};line-height:1.48;letter-spacing:-.023em;
      margin:0;color:${dark ? '#d5e1f4' : '#40536e'};word-break:keep-all}
    .icon{position:absolute;right:${w(.079)};top:${w(ipad ? .062 : .15)};width:${w(ipad ? .100 : .145)};
      border-radius:22%;box-shadow:0 0 0 2px ${dark ? '#51637b' : '#c7d4e8'}}
    .surfaces{display:flex;align-items:center;justify-content:center;gap:${w(.12)};padding:0 0 ${w(.035)}}
    figure{margin:0;text-align:center;color:#d5e1f4;font-size:${w(ipad ? .018 : .026)};font-weight:600}
    figure img{display:block;margin:0 auto ${w(.009)};border-radius:19%;box-shadow:0 0 0 2px #526788}
    .widget-example{width:${w(ipad ? .15 : .23)}}
    .icon-example{width:${w(ipad ? .095 : .15)}}
    main{flex:1;min-height:0;display:flex;align-items:stretch;justify-content:center;padding:0 ${w(.04)} ${w(.04)}}
    .screen{min-width:0;min-height:0;width:auto;max-width:100%;height:100%;object-fit:contain;border-radius:${w(.024)};
      box-shadow:0 0 0 2px ${dark ? '#71829d' : '#cfdbec'},0 10px 60px #0c1c361f}
    </style><body><header><div class="brand">주디 · 주차 어디?</div><h1>${scene.headline}</h1>
    ${icon && !widget ? '<img class="icon" alt="주차한 차 앱 아이콘" src="'+imageURI(icon,'png')+'">' : ''}
    <p>${scene.caption}</p></header>
    ${widget ? '<div class="surfaces"><figure><img class="widget-example" alt="저장한 위치를 표시한 위젯" src="'+imageURI(widget,'png')+'"><figcaption>홈 화면 위젯</figcaption></figure><figure><img class="icon-example" alt="지붕에 B2가 적힌 자동차 아이콘" src="'+imageURI(icon,'png')+'"><figcaption>층수 앱 아이콘</figcaption></figure></div>' : ''}
    <main><img class="screen" alt="앱 실제 화면" src="${imageURI(shot,'jpeg')}"></main></body></html>`;
}

export async function buildGallery({sourceRoot, output, playwrightModule, chrome}) {
  const captureManifest = await readFile(resolve(sourceRoot, 'manifest.json'));
  const raw = JSON.parse(captureManifest);
  if (raw.captureSource !== 'iOS Simulator framebuffer' || raw.dataSource !== 'built-in local demo') {
    throw Error('A current native capture manifest is required');
  }
  for (const [path, sha] of Object.entries(raw.productSourceHashes)) {
    if (!/^(?:lib\/|ios\/|assets\/|pubspec\.(?:yaml|lock)$)/.test(path) || path.split('/').includes('..')) {
      throw Error('Invalid product source path');
    }
    if (hash(await readFile(path)) !== sha) throw Error('Product changed after capture: '+path);
  }
  const {chromium} = await import(playwrightModule ? pathToFileURL(resolve(playwrightModule)).href : 'playwright');
  if (raw.widget?.file !== 'small-widget.png' || raw.widget.sourceSHA256 !== raw.productSourceHashes['ios/ParkingWidget/ParkingWidget.swift']) {
    throw Error('A widget render from the captured product is required');
  }
  const widget = await readFile(resolve(sourceRoot,raw.widget.file));
  if (hash(widget) !== raw.widget.sha256) throw Error('Widget render checksum mismatch');
  const release = /^version:\s*([\d.]+)\+(\d+)$/m.exec(await readFile('pubspec.yaml','utf8'));
  if (!release) throw Error('Expected a Flutter release version and build number');
  await mkdir(output, {recursive:false});
  const browser = await chromium.launch({executablePath: chrome, headless:true});
  const manifest = {sourceCommit:raw.baseCommit,targetVersion:release[1],targetBuild:release[2],locale:'ko',
    captureSource:raw.captureSource,captureManifestSHA256:hash(captureManifest),dataSource:raw.dataSource,devices:[]};
  try {
    for (const [family,width,height] of [['iphone',1320,2868],['ipad',2064,2752]]) {
      const device = raw.devices.find(d=> d.deviceFamily === family);
      if (!device || device.screenshots.length !== scenes.length) throw Error('Missing native captures for '+family);
      const path = resolve(output, family);
      await mkdir(path);
      const page = await browser.newPage({viewport:{width,height},deviceScaleFactor:1});
      const screenshots = [];
      for (const scene of scenes) {
        const file = scene.id+'.jpg';
        const entry = device.screenshots.find(item=>item.file===file);
        const rawImage = await verifiedFile(resolve(sourceRoot,family), entry);
        let icon;
        let iconFile;
        if (scene.icon) {
          iconFile = 'ios/Runner/Assets.xcassets/'+scene.icon+'.appiconset/Icon-App-1024x1024@1x.png';
          icon = await readFile(iconFile);
          if (raw.productSourceHashes[iconFile] !== hash(icon)) throw Error('App icon has changed since capture: '+iconFile);
        }
        const showWidget = scene.id === '03-widget';
        await page.setContent(poster(scene,rawImage,icon,showWidget ? widget : null,width,height));
        await page.evaluate(async({width,height})=>{
          await document.fonts.ready;
          await Promise.all(Array.from(document.images, img=>img.decode()));
          const screen = document.querySelector('.screen');
          if (screen.naturalWidth !== width || screen.naturalHeight !== height) throw Error('Unexpected native dimensions');
          for (const el of document.querySelectorAll('h1,p,img')) {
            const rect = el.getBoundingClientRect();
            if (rect.x < 0 || rect.right > width || rect.y < 0 || rect.bottom > height) throw Error('Caption or screenshot is cut off');
          }
        },{width,height});
        const bytes = await page.screenshot({path:resolve(path,file),type:'jpeg',quality:94});
        const provenance = [{file:family+'/'+file,sha256:entry.sha256,captureSource:raw.captureSource}];
        if (icon) provenance.push({file:iconFile,sha256:hash(icon)});
        if (showWidget) provenance.push(raw.widget);
        screenshots.push({file,width,height,hasAlpha:false,sha256:hash(bytes),provenance});
      }
      await page.close();
      manifest.devices.push({deviceFamily:family,screenshots});
    }
    await writeFile(resolve(output,'manifest.json'), JSON.stringify(manifest,null,2)+'\n');
    await loadUpdateMedia(output);
    return manifest;
  } finally {
    await browser.close();
  }
}

if(process.argv[1] && pathToFileURL(resolve(process.argv[1])).href===import.meta.url) {
  const arg = key=>{const i=process.argv.indexOf(key); return i < 0 ? undefined : process.argv[i+1]};
  await buildGallery({sourceRoot:resolve(arg('--source-root') || 'build/store-media/raw'),
    output:resolve(arg('--output') || 'build/store-media/public'), playwrightModule:process.env.PLAYWRIGHT_MODULE,
    chrome:process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'});
  console.log('Verified ten uploadable App Store screenshots.');
}
