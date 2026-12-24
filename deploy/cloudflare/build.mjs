import { copyFile, cp, mkdir, readFile, rm, stat, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
const source = resolve(here, 'static/index.html');
const output = resolve(here, 'public');
const webExport = process.env.RP_WEB_EXPORT
  ? resolve(process.env.RP_WEB_EXPORT)
  : resolve(here, '../../games/retro_rpg/godot-projects/real-politics/builds/web');

let hasWebBuild = false;
try {
  const info = await stat(resolve(webExport, 'index.html'));
  hasWebBuild = info.isFile();
} catch {
  hasWebBuild = false;
}
if (!hasWebBuild) {
  console.error('No hay export Web de Godot en', webExport);
  console.error('Ejecuta: python scripts/tools/phase3_web_regenerate.py');
  process.exit(1);
}

await rm(output, { recursive: true, force: true });
await mkdir(output, { recursive: true });
await copyFile(source, resolve(output, 'index.html'));
const playDir = resolve(output, 'play');
await cp(webExport, playDir, { recursive: true });
const sideWasm = resolve(playDir, 'index.side.wasm');
const sideInfo = await stat(sideWasm);
const limitBytes = 25 * 1024 * 1024;
if (sideInfo.size >= limitBytes) {
  const chunkSize = 12 * 1024 * 1024;
  const raw = await readFile(sideWasm);
  const parts = [];
  for (let offset = 0, index = 0; offset < raw.length; offset += chunkSize, index += 1) {
    const partName = `index.side.wasm.part${String(index).padStart(2, '0')}`;
    const part = raw.subarray(offset, Math.min(offset + chunkSize, raw.length));
    if (part.length >= limitBytes) {
      console.error('Partición demasiado grande:', partName, part.length);
      process.exit(1);
    }
    await writeFile(resolve(playDir, partName), part);
    parts.push(partName);
  }
  await writeFile(resolve(playDir, 'side-wasm-parts.json'), JSON.stringify({ size: raw.length, parts }, null, 2) + '\n');
  await rm(sideWasm);
  console.log(`index.side.wasm ${sideInfo.size} -> ${parts.length} partes (<25 MiB); el Worker las concatena en /play/index.side.wasm`);
}
console.log('Cloudflare bundle preparado en', output, '(landing + /play/)');
