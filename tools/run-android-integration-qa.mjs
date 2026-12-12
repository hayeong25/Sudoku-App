import { spawnSync } from 'node:child_process';
import { join } from 'node:path';
import { env, platform } from 'node:process';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

function run() {
  const { positionals, values } = parseArgs({
    allowPositionals: true,
    options: { adb: { type: 'string' }, flutter: { type: 'string' } },
  });
  const [device] = positionals;
  if (positionals.length !== 1 || !/^emulator-[0-9]+$/.test(device)) {
    throw new Error(
      'Usage: node tools/run-android-integration-qa.mjs emulator-<port> [--adb <path>] [--flutter <path>]',
    );
  }

  const windows = platform === 'win32';
  const adbName = windows ? 'adb.exe' : 'adb';
  const sdk = env.ANDROID_HOME || env.ANDROID_SDK_ROOT ||
    (windows && env.LOCALAPPDATA ? join(env.LOCALAPPDATA, 'Android', 'Sdk') : '');
  const adb = values.adb ?? (sdk ? join(sdk, 'platform-tools', adbName) : adbName);

  function query(...args) {
    const result = spawnSync(adb, ['-s', device, ...args], {
      encoding: 'utf8',
      timeout: 10_000,
      windowsHide: true,
    });
    if (result.error || result.status !== 0) {
      throw new Error(`Cannot verify QA emulator ${device} with adb ${args.join(' ')}.`);
    }
    return result.stdout.trimEnd().split(/\r*\n/);
  }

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
  const packages = query('shell', 'pm', 'list', 'packages', '-u', 'dev.sudoku.offline');
  if (packages.some((line) => line !== '' && !/^package:[\w.]+$/.test(line))) {
    throw new Error('Unexpected package list from the QA AVD.');
  }
  if (packages.some((line) => /^package:dev\.sudoku\.offline(\.migration)?$/.test(line))) {
    throw new Error('The QA AVD contains the regular or preview app. Use a fresh disposable AVD.');
  }

  const flutter = values.flutter ?? (windows ? 'flutter.bat' : 'flutter');
  const args = [
    'test',
    '--no-pub',
    '-d', device,
    '--dart-define=SUDOKU_DISPOSABLE_TEST=true',
    `--dart-define=SUDOKU_VERIFIED_QA_AVD=${avd}`,
    'integration_test/play_flow_test.dart',
    '--reporter', 'expanded',
  ];
  const options = {
    cwd: fileURLToPath(new URL('..', import.meta.url)),
    stdio: 'inherit',
  };
  console.log(`Running Android integration QA on ${avd} (${device})`);
  let result;
  if (windows && /\.(bat|cmd)$/i.test(flutter)) {
    if (/["%&|<>^!\r\n]/.test(flutter)) {
      throw new Error('The Flutter batch file path contains an unsupported shell character.');
    }
    // cmd accepts batch files. All other arguments are fixed or validated above.
    result = spawnSync(`"${flutter}" ${args.join(' ')}`, { ...options, shell: true });
  } else {
    result = spawnSync(flutter, args, options);
  }
  if (result.error) throw result.error;
  return result.status ?? 1;
}

try {
  process.exitCode = run();
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
