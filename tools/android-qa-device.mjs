const protectedPackages = new Set([
  'package:dev.sudoku.offline',
  'package:dev.sudoku.offline.migration',
  'package:dev.cellbirch.sudoku',
]);

export function verifyQaDevice(device, query) {
  if (query('get-state').join('\n') !== 'device') {
    throw new Error(`${device} must be online.`);
  }
  const [avd, response, ...extra] = query('emu', 'avd', 'name');
  if (!/^CellbirchQa(24|36)$/.test(avd) || response !== 'OK' || extra.length) {
    throw new Error('An isolated CellbirchQa24 or CellbirchQa36 AVD is required.');
  }
  const expectedApi = avd.slice('CellbirchQa'.length);
  if (query('shell', 'getprop', 'ro.build.version.sdk').join('\n') !== expectedApi) {
    throw new Error('The Android API level does not match the QA AVD name.');
  }
  if (query('shell', 'getprop', 'sys.boot_completed').join('\n') !== '1') {
    throw new Error('The QA AVD is still starting.');
  }
  const packages = query('shell', 'pm', 'list', 'packages', '-u');
  if (packages.some((line) => line !== '' && !/^package:[\w.]+$/.test(line))) {
    throw new Error('Unexpected package list from the QA AVD.');
  }
  const installed = packages.find((line) => protectedPackages.has(line));
  if (installed) {
    const id = installed.slice('package:'.length);
    throw new Error(`The QA AVD contains ${id}. Use a fresh disposable AVD.`);
  }
  return avd;
}
