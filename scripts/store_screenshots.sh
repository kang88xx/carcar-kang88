#!/usr/bin/env bash
# Capture current App Store screenshots on dedicated iOS Simulators.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v flutter >/dev/null
command -v xcrun >/dev/null
python3 - <<'PY'
import hashlib, json, os, re, selectors, signal, subprocess, time
from pathlib import Path

root = Path.cwd()
out = Path(os.environ.get('CARCAR_STORE_OUTPUT', root / 'build/store-media/raw')).resolve()
out.mkdir(parents=True, exist_ok=True)
if any(out.iterdir()):
    raise SystemExit(f'Choose an empty CARCAR_STORE_OUTPUT directory: {out}')
scenes = {'01-home', '02-parking-entry', '03-widget', '04-history', '05-family'}
devices = [('iphone', 'iPhone 18 Pro Max', 1320, 2868),
           ('ipad', 'iPad Pro 13-inch (M5)', 2064, 2752)]

def output(args):
    return subprocess.check_output(args, text=True).strip()

def catalog(kind):
    return json.loads(output(['xcrun', 'simctl', 'list', kind, '--json']))[kind]

def checksum(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def product_hashes():
    paths = ['lib', 'ios/Runner', 'ios/Runner.xcodeproj', 'ios/Shared', 'ios/ParkingWidget', 'assets', 'pubspec.yaml', 'pubspec.lock']
    files = output(['git', 'ls-files', '-c', '-o', '--exclude-standard', '--', *paths]).splitlines()
    return {p:checksum(root / p) for p in files if (root / p).is_file()}

manifest = {'baseCommit':output(['git','rev-parse','HEAD']),
            'productSourceHashes':product_hashes(), 'captureSource':'iOS Simulator framebuffer',
            'dataSource':'built-in local demo', 'devices':[]}
for family, model, width, height in devices:
    dtype = next(t['identifier'] for t in catalog('devicetypes') if t['name'] == model)
    compatible = [r for r in catalog('runtimes') if r.get('isAvailable') and
                  any(t['identifier'] == dtype for t in r.get('supportedDeviceTypes',[]))]
    runtime = max(compatible, key=lambda r: tuple(map(int,r['version'].split('.'))))['identifier']
    name = 'Judi Store ' + family
    available = catalog('devices')
    matches = [d for d in available.get(runtime,[]) if d['name'] == name and d['deviceTypeIdentifier'] == dtype]
    if len(matches) > 1 or matches and matches[0]['state'] != 'Shutdown':
        raise SystemExit(f'Capture simulator is already in use: {name}')
    udid = matches[0]['udid'] if matches else output(['xcrun','simctl','create',name,dtype,runtime])
    assert any(d['udid'] == udid and d['name'] == name and d['isAvailable'] for d in catalog('devices')[runtime])
    target = out / family
    target.mkdir()
    proc = None
    widget = None
    subprocess.run(['xcrun','simctl','boot',udid], check=True)
    try:
        subprocess.run(['xcrun','simctl','bootstatus',udid,'-b'],check=True)
        subprocess.run(['xcrun','simctl','status_bar',udid,'override','--batteryState','charged','--batteryLevel','100'],check=True)
        env = dict(os.environ, CARCAR_QA_ARTIFACT_DIR=str(target))
        args = ['flutter','drive','--no-pub','-d',udid,
                '--target=integration_test/store_screenshots_test.dart','--driver=test_driver/native_qa_driver.dart',
                '--dart-define=CARCAR_STORE_SIMULATOR=true','--dart-define=CARCAR_STORE_DEVICE_ID='+udid,
                '--dart-define=CARCAR_STORE_RENDER_WIDGET='+str(family == 'ipad').lower(),
                '--dart-define=SUPABASE_URL=','--dart-define=SUPABASE_PUBLISHABLE_KEY=']
        proc = subprocess.Popen(args, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
        captured = {}
        pending = b''
        deadline = time.monotonic()+600
        with selectors.DefaultSelector() as selector, (target/'integration.log').open('wb') as log:
            selector.register(proc.stdout,selectors.EVENT_READ)
            while selector.get_map():
                if time.monotonic()>deadline:
                    raise RuntimeError(f'Capture timed out; see {log.name}')
                for key,_ in selector.select(timeout=2):
                    data = os.read(key.fd,65536)
                    if not data:
                        selector.unregister(key.fileobj)
                        continue
                    log.write(data)
                    log.flush()
                    pending += data
                    while b'\n' in pending:
                        line,pending = pending.split(b'\n',1)
                        mark = re.search(rb'\[CARCAR_STORE\] capture:([a-z0-9-]+)',line)
                        if not mark:
                            continue
                        scene = mark[1].decode()
                        assert scene in scenes and scene not in captured
                        time.sleep(0.7)
                        image = target/(scene+'.jpg')
                        subprocess.run(['xcrun','simctl','io',udid,'screenshot','--type=jpeg',str(image)],check=True)
                        info = output(['sips','-g','pixelWidth','-g','pixelHeight','-g','hasAlpha',str(image)])
                        if f'pixelWidth: {width}' not in info or f'pixelHeight: {height}' not in info or 'hasAlpha: no' not in info:
                            raise RuntimeError(f'Unexpected screenshot size or transparency: {info}')
                        captured[scene] = {'file':image.name,'width':width,'height':height,'hasAlpha':False,'sha256':checksum(image)}
                        if family == 'ipad' and scene == '01-home':
                            # Flutter drive may uninstall the app at test exit.
                            # Read its confirmed App Group data while the UI is live.
                            widget = subprocess.Popen(['python3','scripts/render_store_widget.py',udid,
                                str(out/'small-widget.png')],stdout=subprocess.PIPE,text=True)
        if proc.wait() or set(captured)!=scenes:
            raise RuntimeError(f'Capture failed, see {log.name}')
        observations = json.loads((target/'observations.json').read_text())
        if observations.get('localDemoSaveVerified') is not True:
            raise RuntimeError('The captured save was not verified')
        if family == 'ipad':
            result = widget.communicate(timeout=45)[0]
            if widget.returncode != 0:
                raise RuntimeError('Native widget render failed')
            manifest['widget'] = json.loads(result)
            if manifest['widget']['savedPosition'] != observations['savedPosition']:
                raise RuntimeError('Widget and confirmed app position differ')
        manifest['devices'].append({'deviceFamily':family,'model':model,'runtime':runtime,
            'savedPosition':observations['savedPosition'],'screenshots':[captured[s] for s in sorted(scenes)]})
    finally:
        if widget and widget.poll() is None:
            widget.terminate()
            widget.wait(timeout=10)
        if proc and proc.poll() is None:
            os.killpg(proc.pid,signal.SIGTERM)
            proc.wait(timeout=15)
        subprocess.run(['xcrun','simctl','status_bar',udid,'clear'],check=False)
        subprocess.run(['xcrun','simctl','shutdown',udid],check=False)
if product_hashes()!=manifest['productSourceHashes']:
    raise RuntimeError('Product source changed during capture. Capture again from a stable checkout.')
(out/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
print('Verified five native screenshots per device family.')
PY
