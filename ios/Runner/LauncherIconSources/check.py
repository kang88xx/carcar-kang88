"""Validate icon catalogs and raster outputs without third-party dependencies."""
import hashlib
import json
import struct
import zlib
from pathlib import Path

root = Path(__file__).resolve().parents[3]

# assets/launcher/generate.cjs records the SHA-256 of every PNG it writes, so a
# swapped, stale, missing or extra icon is reported by name.
manifest = json.loads((root / 'assets/launcher/manifest.json').read_text())
problems = []
for name, sha in manifest.items():
    if not (root / name).is_file():
        problems.append(f'missing: {name}')
    elif hashlib.sha256((root / name).read_bytes()).hexdigest() != sha:
        problems.append(f'not the generated image: {name}')
for pattern in [
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png',
    'ios/Runner/Assets.xcassets/AppIconFloor*.appiconset/*.png',
    'android/app/src/main/res/*/ic_launcher*.png',
    'web/*.png',
    'web/icons/*.png',
    'assets/brand/parking-*.png',
]:
    found = {path.relative_to(root).as_posix() for path in root.glob(pattern)}
    assert found, f'no icons match {pattern}'
    problems += [f'not in manifest.json: {name}' for name in sorted(found - manifest.keys())]
assert not problems, f'{len(problems)} launcher icon problem(s), run assets/launcher/generate.cjs:\n' + '\n'.join(problems)

catalog = root / 'ios/Runner/Assets.xcassets'
names = ['Blue', 'Black', 'White', 'Gold', 'Mint', 'Purple', 'Red', 'Gray'] + [f'FloorF{i}' for i in range(1, 6)] + [f'FloorB{i}' for i in range(1, 7)]
project = (root / 'ios/Runner.xcodeproj/project.pbxproj').read_text()
expected = 'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "' + ' '.join('AppIcon' + n for n in names) + '";'
assert project.count(expected) == 3, 'Debug, Profile and Release must include all icons'
checked = 0
for name in [''] + names:
    folder = catalog / ('AppIcon' + name + '.appiconset')
    contents = json.loads((folder / 'Contents.json').read_text())
    assert any(i['idiom'] == 'ios-marketing' for i in contents['images'])
    assert any(i['idiom'] == 'iphone' for i in contents['images'])
    assert any(i['idiom'] == 'ipad' for i in contents['images'])
    for image in contents['images']:
        png = (folder / image['filename']).read_bytes()
        assert png[:8] == b'\x89PNG\r\n\x1a\n'
        width, height, depth, color = struct.unpack('>IIBB', png[16:26])
        size = int(float(image['size'].split('x')[0]) * int(image['scale'][:-1]))
        assert (width, height, depth, color) == (size, size, 8, 2), 'Opaque RGB dimensions required'
        offset = 8
        compressed = b''
        while offset < len(png):
            length = struct.unpack('>I', png[offset:offset+4])[0]
            content = png[offset+4:offset+8+length]
            checksum = struct.unpack('>I', png[offset+8+length:offset+12+length])[0]
            assert zlib.crc32(content) == checksum
            if content[:4] == b'IDAT': compressed += content[4:]
            offset += length + 12
        pixels = zlib.decompress(compressed)
        assert len(pixels) == size * (size * 3 + 1)
        checked += 1


def rgba_pixels(png):
    width, height, depth, color = struct.unpack('>IIBB', png[16:26])
    assert (depth, color) == (8, 6), 'RGBA layer required'
    offset, compressed = 8, b''
    while offset < len(png):
        length = struct.unpack('>I', png[offset:offset+4])[0]
        content = png[offset+4:offset+8+length]
        if content[:4] == b'IDAT': compressed += content[4:]
        offset += length + 12
    data = zlib.decompress(compressed)
    stride = width * 4
    rows, above = [], bytearray(stride)
    for y in range(height):
        start = y * (stride + 1)
        kind, row = data[start], bytearray(data[start+1:start+1+stride])
        assert kind <= 4, 'Unknown PNG row filter'
        for i in range(stride):
            left = row[i-4] if i >= 4 else 0
            up = above[i]
            corner = above[i-4] if i >= 4 else 0
            if kind == 1: row[i] = (row[i] + left) & 255
            elif kind == 2: row[i] = (row[i] + up) & 255
            elif kind == 3: row[i] = (row[i] + (left + up) // 2) & 255
            elif kind == 4:
                guess = left + up - corner
                nearest = min((left, up, corner), key=lambda v: abs(guess - v))
                row[i] = (row[i] + nearest) & 255
        rows.append(row)
        above = row
    return width, lambda x, y: tuple(rows[y][x*4:x*4+4])


# Positions below are in the car's own coordinates from assets/launcher/generate.cjs:
# origin at the canvas centre, 1024 units wide, scaled 0.9 (round-mask layout)
# and 2/3 (72dp viewport of the 108dp adaptive canvas).
def car_alpha(path):
    size, pixel = rgba_pixels(path.read_bytes())
    assert size == 432, f'{path.name}: xxxhdpi layer must be 432px'
    for x, y in [(0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1)]:
        assert pixel(x, y)[3] == 0, f'{path.name}: corners must be transparent'
    def at(v): return round(size * (512 + v * 0.9 * 2 / 3) / 1024)
    return lambda x, y: pixel(at(x), at(y))[3]


# The label is centred on y=86 with capitals 211 units high (288 * 0.733).
label_rows = range(86 - 100, 86 + 101, 8)
roof_columns = range(-190, 191, 4)
floors = [f'f{i}' for i in range(1, 6)] + [f'b{i}' for i in range(1, 7)]
res = root / 'android/app/src/main/res'
seen = {}
for icon in ['ic_launcher'] + [f'ic_launcher_floor_{floor}' for floor in floors]:
    xml = (res / f'mipmap-anydpi-v33/{icon}.xml').read_text()
    assert f'@mipmap/{icon}_monochrome"' in xml, f'{icon}: v33 monochrome layer missing'

    foreground = car_alpha(res / f'mipmap-xxxhdpi/{icon}_foreground.png')
    assert foreground(0, -50) == 255, f'{icon}: foreground roof must be opaque'

    # Android 13+ themed icons use only alpha, so the windscreen and the floor
    # label must be holes in the otherwise opaque car.
    path = res / f'mipmap-xxxhdpi/{icon}_monochrome.png'
    mono = car_alpha(path)
    assert mono(0, -50) == 255, f'{icon}: monochrome roof must be opaque above the label'
    assert mono(0, -170) == 0, f'{icon}: monochrome windscreen must be transparent'
    if icon == 'ic_launcher':
        assert all(mono(x, y) == 255 for x in roof_columns for y in label_rows), 'default monochrome roof must be uninterrupted'
    else:
        # F and B both start with an upright: one column left of centre is clear
        # for the full height of the capitals.
        assert any(all(mono(x, y) == 0 for y in label_rows) for x in range(-190, 0, 4)), f'{icon}: label must be cut out of the monochrome roof'
    twin = seen.setdefault(path.read_bytes(), icon)
    assert twin == icon, f'{icon}: monochrome layer is identical to {twin}'
print(f'PASS: {len(manifest)} PNG match manifest.json, {len(names)} alternate catalogs and the default, {checked} iPhone/iPad/marketing entries, RGB PNG integrity, 3 build configurations, {len(seen)} adaptive foreground and themed monochrome layers')
