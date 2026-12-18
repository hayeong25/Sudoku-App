import { spawnSync } from 'node:child_process';
import { join } from 'node:path';
import { env, platform } from 'node:process';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

import { verifyQaDevice } from './android-qa-device.mjs';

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

  const avd = verifyQaDevice(device, query);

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
