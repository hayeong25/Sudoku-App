import assert from 'node:assert/strict';
import { test } from 'node:test';

import { verifyQaDevice } from './android-qa-device.mjs';

const packageCommand = 'shell pm list packages -u';
const defaultResponses = {
  'get-state': ['device'],
  'emu avd name': ['CellbirchQa36', 'OK'],
  'shell getprop ro.build.version.sdk': ['36'],
  'shell getprop sys.boot_completed': ['1'],
  [packageCommand]: ['package:com.android.settings'],
};

function verify(overrides) {
  const responses = { ...defaultResponses, ...overrides };
  return verifyQaDevice('emulator-5554', (...args) => {
    const command = args.join(' ');
    assert.ok(Object.hasOwn(responses, command), `Unexpected command: ${command}`);
    return responses[command];
  });
}

for (const appId of [
  'dev.sudoku.offline',
  'dev.sudoku.offline.migration',
  'dev.cellbirch.sudoku',
]) {
  test(`rejects a QA emulator containing ${appId}`, () => {
    assert.throws(
      () => verify({ [packageCommand]: ['package:com.android.settings', `package:${appId}`] }),
      { message: `The QA AVD contains ${appId}. Use a fresh disposable AVD.` },
    );
  });
}

test('accepts clean approved API 24 and API 36 QA emulators', () => {
  assert.equal(verify(), 'CellbirchQa36');
  assert.equal(verify({
    'emu avd name': ['CellbirchQa24', 'OK'],
    'shell getprop ro.build.version.sdk': ['24'],
    [packageCommand]: ['package:dev.sudoku.offline.example'],
  }), 'CellbirchQa24');
});

test('rejects devices without a verified QA configuration', () => {
  assert.throws(() => verify({ 'get-state': ['offline'] }), /must be online/);
  assert.throws(() => verify({ 'emu avd name': ['OtherAvd', 'OK'] }), /isolated/);
  assert.throws(() => verify({ 'emu avd name': ['CellbirchQa36', 'ERROR'] }), /isolated/);
  assert.throws(() => verify({ 'shell getprop ro.build.version.sdk': ['24'] }), /API level/);
  assert.throws(() => verify({ 'shell getprop sys.boot_completed': ['0'] }), /still starting/);
  assert.throws(() => verify({ [packageCommand]: ['permission denied'] }), /Unexpected package list/);
});
