import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const rootDir = process.cwd();
const frontendDir = path.join(rootDir, 'frontend');
const envDir = path.join(frontendDir, 'env');
const envFile = path.join(envDir, 'app.env.json');
const flutterBinDir = path.join(rootDir, 'flutter', 'bin');
const flutterBin = path.join(flutterBinDir, 'flutter');

fs.mkdirSync(envDir, { recursive: true });
fs.writeFileSync(
  envFile,
  JSON.stringify(
    { SIGNALING_URL: process.env.SIGNALING_URL || '/realtime' },
    null,
    2
  )
);

const env = {
  ...process.env,
  PATH: `${flutterBinDir}:${process.env.PATH || ''}`,
};

execFileSync(
  fs.existsSync(flutterBin) ? flutterBin : 'flutter',
  [
    'build',
    'web',
    '--release',
    '--no-web-resources-cdn',
    '--dart-define-from-file=env/app.env.json',
  ],
  {
    cwd: frontendDir,
    env,
    stdio: 'inherit',
  }
);
