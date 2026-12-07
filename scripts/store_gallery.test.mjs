import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp, writeFile, rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {scenes, verifiedFile} from './build_store_gallery.mjs';

test('gallery shows the actual location and entry before widget, history and family', () => {
  assert.deepEqual(scenes.map(s=>s.id), ['01-home','02-parking-entry','03-widget','04-history','05-family']);
  assert.equal(scenes[0].icon, 'AppIcon');
  assert.equal(scenes[2].icon, 'AppIconFloorB2');
});

test('source integrity rejects a replaced image or unsafe input path', async () => {
  const root = await mkdtemp(join(tmpdir(),'carcar-gallery-'));
  try {
    const bytes = Buffer.from('capture');
    await writeFile(join(root,'capture.jpg'),bytes);
    const entry = {file:'capture.jpg',sha256:createHash('sha256').update(bytes).digest('hex')};
    assert.deepEqual(await verifiedFile(root,entry),bytes);
    await writeFile(join(root,'capture.jpg'),'changed');
    await assert.rejects(verifiedFile(root,entry),/hash mismatch/);
    await assert.rejects(verifiedFile(root,{...entry,file:'../private.jpg'}),/Invalid source path/);
  } finally {
    await rm(root,{recursive:true});
  }
});
