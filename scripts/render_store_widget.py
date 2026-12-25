"""Render the shipped small widget with the location saved by the capture test."""
import hashlib
import json
import platform
import plistlib
import subprocess
import sys
import tempfile
import time
from pathlib import Path


def render_widget(device, output):
    def xcrun(*args):
        return subprocess.check_output(['xcrun', *args], text=True).strip()

    group = 'group.com.kang88.carcar'
    container = Path(xcrun('simctl', 'get_app_container', device, 'com.kang88.carcar', group))
    preferences = container / 'Library' / 'Preferences' / f'{group}.plist'
    # cfprefsd persists the suite asynchronously after UserDefaults.set returns.
    start = time.monotonic()
    deadline = start + 25
    while time.monotonic() < deadline:
        snapshot = (plistlib.loads(preferences.read_bytes()).get('parkingSnapshot', {})
                    if preferences.is_file() else {})
        label = snapshot.get('locationLabel')
        if snapshot.get('isDemo') is True and isinstance(label, str) and label.strip():
            break
        if time.monotonic() - start < .25:
            print(f'Waiting for App Group plist (file={preferences.is_file()}, '
                  f'demo={snapshot.get("isDemo") is True}, snapshot={bool(snapshot)}, '
                  f'floor={bool(snapshot.get("floor"))}, label={bool(label)})', file=sys.stderr)
        time.sleep(.25)
    else:
        raise ValueError('Widget must contain a saved demo location')
    print(f'Confirmed demo App Group value after {time.monotonic()-start:.2f}s', file=sys.stderr)
    view_path = Path('ios/ParkingWidget/ParkingWidget.swift')
    source = view_path.read_text()
    # Compile the actual entry, palette and view; the timeline provider uses App
    # Group credentials and is unnecessary when the confirmed snapshot is supplied.
    entry = source[:source.index('private struct ParkingProvider:')]
    view = source[source.index('private enum WidgetPalette'):source.index('struct ParkingHomeWidget:')]
    renderer = '''
@main struct StoreWidgetRenderer {
    @MainActor static func main() throws {
        let values = try JSONDecoder().decode([String:String].self,
            from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
        let entry = ParkingEntry(date: Date(), snapshot: values, isDemo: true)
        let view = ParkingWidgetView(entry: entry)
            .frame(width: 170, height: 170).background(WidgetPalette.ink)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        guard let bytes = renderer.uiImage?.pngData() else {
            throw CocoaError(.fileWriteUnknown)
        }
        try bytes.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
    }
}'''
    output = Path(output).resolve()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        (work/'Render.swift').write_text(entry + view + renderer)
        (work/'snapshot.json').write_text(json.dumps({k:v for k,v in snapshot.items()
                                                       if k in ('locationLabel','updatedAt')},ensure_ascii=False))
        sdk = xcrun('--sdk','iphonesimulator','--show-sdk-path')
        arch = platform.machine()
        subprocess.run(['xcrun','--sdk','iphonesimulator','swiftc','-parse-as-library','-sdk',sdk,'-target',f'{arch}-apple-ios17.0-simulator',
                        str(work/'Render.swift'),'-o',str(work/'render')],check=True)
        xcrun('simctl','spawn',device,str(work/'render'),str(work/'snapshot.json'),str(output))
    data_container = Path(xcrun('simctl','get_app_container',device,'com.kang88.carcar','data'))
    (data_container/'tmp'/'store-widget-ready').write_text(label)
    return {'file':output.name,'savedPosition':label,'captureSource':'production widget SwiftUI view rendered with its saved App Group snapshot',
            'sourceSHA256':hashlib.sha256(view_path.read_bytes()).hexdigest(),
            'sha256':hashlib.sha256(output.read_bytes()).hexdigest()}


if __name__ == '__main__':
    print(json.dumps(render_widget(*sys.argv[1:])))
