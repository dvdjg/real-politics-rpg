import { copyFile, mkdir, rm } from 'node:fs/promises';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
const source = resolve(here, 'static/index.html');
const output = resolve(here, 'public');

await rm(output, { recursive: true, force: true });
await mkdir(output, { recursive: true });
await copyFile(source, resolve(output, 'index.html'));
console.log('Cloudflare bundle preparado en', output);
console.log('La build web de Godot se podrá copiar aquí en la Fase 3; los assets grandes van a GitHub Releases/Pages.');
