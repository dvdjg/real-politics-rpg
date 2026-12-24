# 24 — Acceso LAN para otras IA (Legion): imágenes, vídeo y administración

Documento operativo para que **otras IA/agentes en la misma red local** puedan
comprobar acceso, interrogar qué hay disponible, generar imágenes y vídeo con
prompts complejos, elegir modelo/configuración y administrar el servicio. Incluye
una guía específica para **regenerar imágenes muy deterioradas**.

> **Antes de nada, verifica el acceso** con la sección 2. No asumas que
> `legion` resuelve por nombre en todas las máquinas: si falla, usa la IP
> `192.168.1.136`.

---

## 1. Resumen del servicio (comprobado el 2026-12-22)

| Elemento | Valor |
|---|---|
| Host | `LEGION` (Windows; perfil de red `Private`, interfaz Ethernet) |
| IP LAN | `192.168.1.136/24` |
| Alias | `legion` / `http://legion:8000` (resuelve en Windows por NetBIOS/LLMNR) |
| IP virtual | `172.23.240.1` (vEthernet WSL/Hyper-V: no usar desde la LAN) |
| ComfyUI | 0.42.0 + frontend 1.57.1; escucha en `0.0.0.0:8000` (API + UI web) |
| URL API/UI | `http://legion:8000` o `http://192.168.1.136:8000` |
| Ollama | `http://legion:11434` (también accesible por IP; cometido a visión/QA) |
| GPU | NVIDIA GeForce RTX 5080 Laptop GPU, 16 GB VRAM (15,9 GB visibles) |
| RAM | ~64 GB |
| Firewall | Regla `ComfyUI Legion LAN 8000`: TCP 8000, entrada, `Private`, `LocalSubnet` |
| Datos ComfyUI | `C:\Users\dvdjg\Documents\ComfyUI` (`input/`, `output/`, `models/`, `user/`) |
| Repo de herramientas | `C:\Users\dvdjg\Documents\programa\AI\Amiga\Asset-Generator` |

**Evidencia de acceso verificada:** desde el propio Legion y desde WSL (Ubuntu)
se obtuvo HTTP 200 en `http://192.168.1.136:8000/system_stats`. Desde WSL el
nombre `legion` **no** resolvió (`curl` falló); si se usa una máquina Linux/macOS
sin DNS local, usar la IP o añadir `192.168.1.136 legion` a su `/etc/hosts`.

**Seguridad:** la API no tiene autenticación. Cualquiera en la subred puede
enviar prompts, leer salidas y consumir GPU. Úsala solo en red privada de
confianza y no publiques el puerto en el router. La gestión de ComfyUI-Manager
(instalar nodos/modelos) queda restringida por LAN porque el servidor escucha
fuera de loopback; esa administración se hace en Legion (ver sección 8).

### Arrancar y parar

En el escritorio de Legion hay dos accesos directos:

- **Arrancar ComfyUI** → `scripts\start_comfyui.ps1` (arranca el backend en
  `0.0.0.0:8000`, espera a que `/system_stats` responda y muestra las URLs).
- **Parar ComfyUI** → `scripts\stop_comfyui.ps1` (detiene el Python de ComfyUI y
  Comfy Desktop si está abierto; comprueba que el puerto quede libre).

Scripts equivalentes:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\start_comfyui.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\stop_comfyui.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\setup_comfyui_firewall.ps1
```

- Log del backend: `C:\Users\dvdjg\Documents\ComfyUI\user\comfyui_8000.log`.
- No uses a la vez el acceso antiguo **Comfy Desktop** (ese arranca escuchando
  solo en `127.0.0.1` y ocupa el puerto 8000). Si está abierto, pulsa antes
  **Parar ComfyUI**.
- El servidor no es un servicio de Windows: tras reiniciar Legion hay que pulsar
  **Arrancar ComfyUI**.
- La UI web de ComfyUI también está disponible en `http://legion:8000/`.

### Acceso por SMB: `\\LEGION`

Habilitado con `scripts\setup_windows_sharing.ps1` (requiere administrador):
servidor SMB publicado (`ServerHidden=false`), descubrimiento de red y
compartición de archivos activos en el perfil `Private`, servicios
`LanmanServer`/`FDResPub`/`lmhosts` en automático y NetBIOS `LEGION`
registrado en Ethernet.

- En otros equipos Windows: Explorador → `\\LEGION` (o directamente
  `\\LEGION\Legion-IA`). El acceso anónimo/invitado no está habilitado.
- **Cuenta para SMB**: `LEGION\ia` (usuario local estándar, solo lectura; la
  contraseña la entrega el administrador y no figura en este documento). Se
  creó porque `dvdjg` es una **cuenta Microsoft**: para SMB no vale el PIN de
  Windows Hello, y `LEGION\dvdjg` suele fallar con la contraseña de la cuenta
  (alternativa: usuario `MicrosoftAccount\<correo>` + contraseña de Microsoft).
  Prueba desde otro Windows:

  ```cmd
  net use \\LEGION\Legion-IA <contraseña> /user:LEGION\ia
  dir \\LEGION\Legion-IA
  ```

- Recursos de **solo lectura** para usuarios autenticados:
  - `\\LEGION\Legion-IA` → `C:\Users\Public\Legion-IA` (documentación y
    plantillas para IA).
  - `\\LEGION\Public` → `C:\Users\Public`.
- Recurso de **lectura/escritura**: `\\LEGION\programa` →
  `C:\Users\dvdjg\Documents\programa`, con permiso `Change`/`Modify` para
  `LEGION\ia` (administradores: control total). Solo `ia` y administradores
  tienen acceso; escribe con cuidado porque es la carpeta de proyectos real.
- Copia pública para otras IA (actualizar tras cambiar el repo):
  `\\LEGION\Legion-IA\24-acceso-ia-lan.md`,
  `\\LEGION\Legion-IA\workflows\api\` y
  `\\LEGION\Legion-IA\lan_access_check.py` (también accesibles bajo
  `\\LEGION\Public\Legion-IA\...`).
- En Linux/macOS usar `smb://legion/Public` o `smb://192.168.1.136/Public`; si
  el nombre no resuelve, usar la IP o añadir `192.168.1.136 legion` a hosts/DNS.
- Solo expone `C:\Users\Public`; el resto de discos y el repo no se comparten
  por SMB.

---

## 2. Verificación previa obligatoria (preflight)

Cualquier IA debe hacer esta comprobación antes de generar. Si falla, no enviar
trabajos: diagnosticar con la tabla de la sección 9.

```bash
# 1) Resolución de nombre (si falla, usar 192.168.1.136)
ping legion
# 2) Salud + hardware/versión
curl -s http://legion:8000/system_stats
# 3) Alternativa por IP
curl -s http://192.168.1.136:8000/system_stats
# 4) Cola
curl -s http://legion:8000/queue
```

PowerShell:

```powershell
Invoke-RestMethod http://legion:8000/system_stats
(Invoke-RestMethod http://legion:8000/queue) | ConvertTo-Json -Depth 5
```

Debe responder un JSON con `system.comfyui_version`, `devices[0].name` con
`NVIDIA GeForce RTX 5080 Laptop GPU` y `devices[0].vram_total` > 0. Si
`/system_stats` no responde: servicio parado, IP cambiada, firewall o máquina
apagada.

Verificación completa (modelos y nodos clave) desde el repo o copiando el
script a cualquier máquina con Python 3 (solo stdlib):

```bash
python tools/lan_access_check.py --url http://legion:8000
python tools/lan_access_check.py --url http://192.168.1.136:8000 --json
```

Devuelve exit code 0 y `OK: acceso y nodos clave verificados.` cuando hay
conexión y existen los nodos usados por las plantillas. Comprueba
`/system_stats`, `/queue`, `/models/<carpeta>` y `/object_info/<nodo>`.

---

## 3. Interrogar qué hay disponible

### 3.1 Endpoints de consulta (GET)

| Endpoint | Devuelve |
|---|---|
| `/system_stats` | versión, SO, RAM, GPU, VRAM total/libre, paquetes frontend |
| `/models` | lista de carpetas de modelos (`checkpoints`, `loras`, …) |
| `/models/{carpeta}` | archivos de esa carpeta (nombres exactos para los workflows) |
| `/object_info` | catálogo completo de nodos y sus entradas (JSON grande) |
| `/object_info/{Nodo}` | esquema de un nodo concreto (`CheckpointLoaderSimple`, `KSampler`, …) |
| `/queue` | trabajos en curso y pendientes |
| `/history` | historial de trabajos (admite `?max_items=N`) |
| `/history/{prompt_id}` | estado, prompt y salidas de un trabajo |
| `/extensions`, `/features` | extensiones y características activas |

Ejemplos:

```bash
curl -s http://legion:8000/models
curl -s http://legion:8000/models/checkpoints
curl -s http://legion:8000/models/diffusion_models
curl -s http://legion:8000/object_info/CheckpointLoaderSimple
```

### 3.2 Modelos instalados (comprobado en vivo)

| Carpeta | Archivos | Uso principal |
|---|---|---|
| `checkpoints` | `sd_xl_base_1.0.safetensors`, `Illustrious-XL-v1.0.safetensors`, `ltx-2.3-22b-dev-fp8.safetensors`, `ltx-2-19b-dev-fp8.safetensors`, `sam3.1_multiplex_fp16.safetensors` | SDXL general, anime/ilustración, vídeo LTX, segmentación SAM3 |
| `diffusion_models` | `flux-2-klein-4b.safetensors`, `flux1-dev.safetensors`, `flux2_dev_fp8mixed.safetensors`, `qwen_image_edit_2511_fp8mixed.safetensors`, `wan2.2_ti2v_5B_fp16.safetensors` | FLUX.2 Klein, FLUX.1 Dev, FLUX.2 Dev, Qwen-Image-Edit 2511, WAN 2.2 |
| `text_encoders` | `clip_l.safetensors`, `t5xxl_fp16.safetensors`, `qwen_3_4b_fp4_flux2.safetensors`, `umt5_xxl_fp8_e4m3fn_scaled.safetensors`, `gemma_3_12b_ltx_bundle\model.safetensors`, `gemma_3_12B_it_fp4_mixed.safetensors`, `qwen_2.5_vl_7b_fp8_scaled.safetensors`, `mistral_3_small_flux2_bf16.safetensors`, `flux2_klein\model-*` | codificadores de texto por familia |
| `vae` | `ae.safetensors` (FLUX.1), `flux2_klein_vae.safetensors`, `flux2-vae.safetensors`, `wan2.2_vae.safetensors`, `qwen_image_vae.safetensors` | decodificación por familia |
| `loras` | `pixel-art-xl.safetensors`, `Minimalist_flat_icons_XL.safetensors`, `Illustrious_15Way_Hyper_Bara_Mix_Rank128.safetensors`, `fluxbodybuilder-v5.safetensors`, `visible-penis-line-4.safetensors`, `pixel-art-flux2klein.safetensors`, `ltx-2.3-22b-distilled-lora-384.safetensors`, `ltx-2-19b-distilled-lora-384.safetensors` | estilos/identidad; **solo de la arquitectura compatible** |
| `controlnet` | `controlnet-union-sdxl-1.0-promax.safetensors`, `xinsir-controlnet-tile-sdxl-1.0.safetensors` | guía estructural SDXL (canny/pose/depth/tile) |
| `upscale_models` | `4x-UltraSharp.pth` | upscale por tiles |
| `ipadapter` | `ip-adapter-plus_sdxl_vit-h.safetensors` | referencia de estilo/identidad SDXL |
| `model_patches` | `SUPIR-v0F_fp16.safetensors` | presente; **sin workflow SUPIR integrado** en este repo |
| `background_removal` / RMBG | `BiRefNet-general.safetensors` | recorte de fondo |
| `latent_upscale_models` | `ltx-2.3-spatial-upscaler-x2-1.0.safetensors` | upscaler latente LTX |

Notas de compatibilidad:

- **SDXL**: checkpoints SDXL/Illustrious + LoRAs SDXL/Illustrious + ControlNet
  union/tile + IPAdapter SDXL + UltimateSDUpscale + inpaint/detailer.
- **FLUX.1 Dev**: `flux1-dev` + `clip_l` + `t5xxl_fp16` + `ae`; LoRAs de Flux.1
  (`fluxbodybuilder-v5`, `visible-penis-line-4`). No usar LoRAs SDXL.
- **FLUX.2 Klein**: `flux-2-klein-4b` + `qwen_3_4b_fp4_flux2` +
  `flux2_klein_vae`; LoRA `pixel-art-flux2klein`. No usar LoRAs de Flux.1/SDXL.
- **FLUX.2 Dev** (`flux2_dev_fp8mixed` + `mistral_3_small_flux2_bf16` +
  `flux2-vae`) y **Qwen-Image-Edit 2511** (`qwen_image_edit_2511_fp8mixed` +
  `qwen_2.5_vl_7b_fp8_scaled` + `qwen_image_vae`) están instalados y tienen
  blueprints oficiales en ComfyUI, pero este repo **no** trae plantilla propia
  para ellos. Se pueden usar por API construyendo el workflow desde el blueprint
  correspondiente y validándolo.
- **SAM3.1** (`sam3.1_multiplex_fp16.safetensors`) está disponible para
  segmentación (blueprint `Image Segmentation (SAM3)`); no está cableado en las
  plantillas de este repo salvo uso opcional interno de `flux2-edit`.

### 3.3 Presets y nodos personalizados

Presets de imagen del repo (`config/presets.json`): `sdxl`, `pixel`, `flux1`,
`flux2_klein`, `flux1_muscle_realistic`, `flux1_muscle_hyper`,
`flux2_klein_muscle`, `sdxl_muscle_bara`, `flux1_bodybuilder`,
`flux1_bodybuilder_vpl`, `illustrious_base`, `illustrious_hyper_bara`.

Presets de vídeo (`config/video_presets.json`): `wan22_realistic`,
`wan22_fast`, `wan22_lightning`, `ltx23_draft`, `ltx23_quality`.

Custom nodes instalados: `ComfyMath`, `ComfyUI-GGUF`, `comfyui-impact-pack`,
`ComfyUI-LTXVideo`, `comfyui-pixel-art-doctor`, `ComfyUI-RMBG`,
`ComfyUI-seamless-tiling`, `ComfyUI-Universal-Seamless-Tiles`,
`ComfyUI-VideoHelperSuite`, `comfyui_controlnet_aux`, `ComfyUI_IPAdapter_plus`,
`comfyui_sprite_sheet_extractor`, `ComfyUI_UltimateSDUpscale`, `PixelOE`.
ComfyUI-Manager es paquete pip integrado.

Ollama (`http://legion:11434`) expone `qwen3-vl:8b-instruct-q8_0` (visión),
`qwen3:8b`, `qwen2.5-coder:7b` y `gemma3:12b`; útil para describir una imagen
antes de editarla o para QA visual comparativo. Ejemplo de consulta:

```bash
curl -s http://legion:11434/api/chat -H "Content-Type: application/json" -d '{
  "model": "qwen3-vl:8b-instruct-q8_0", "stream": false,
  "messages": [{"role": "user", "content": "Describe esta imagen para reconstruirla",
                 "images": ["<base64 del PNG/JPG>"]}]
}'
```

---

## 4. Elegir modelo y configuración según la necesidad

| Necesidad | Modelo / plantilla | Parámetros recomendados | Coste/notas |
|---|---|---|---|
| Foto o ilustración general | SDXL (`sdxl_txt2img.json`) | 1024×1024, 28 pasos, CFG 6,5, `dpmpp_2m_sde/karras` | ~10–20 s; negativo sí funciona |
| Anime/ilustración estilizada | Illustrious XL (`illustrious_txt2img.json`) | 1024×1024, 30 pasos, CFG 7, `dpmpp_2m_sde/karras` | tags Danbooru + natural; negativo importante |
| Prompt largo y máxima fidelidad semántica | FLUX.1 Dev (`flux1_txt2img.json`) | 1024×1024, 24 pasos, guidance 3,5, `euler/simple`, CFG 1.0 | más pesado; párrafos naturales; negativo casi no influye |
| Iteración rápida / edición / restauración | FLUX.2 Klein (`flux2_klein_txt2img.json`, `flux2_klein_edit.json`) | txt2img: 1024, 20 pasos, CFG 1,25; edit: 12 pasos, CFG 1,25 | ~20–35 s; muy buen seguimiento de prompt; `cfg` 1.0–1.5 |
| Pixel art | SDXL + `pixel-art-xl` o Flux2 Klein + `pixel-art-flux2klein`; post `pixel-snap`, `PixelArtDoctor` | 32–64 px finales, paleta limitada, seed fija | usar la misma arquitectura del modelo base |
| Vídeo texto→vídeo con audio | LTX-2.3 22B (`ltx23_t2v.json`) | draft: 512×320–768×512, 25–121 frames, 8 pasos, CFG 1,0, LoRA distill 0,5; calidad: 30 pasos, CFG 3 | 22B fp8 con offload; probar en pequeño primero |
| Vídeo imagen→vídeo | WAN 2.2 5B (`wan22_i2v.json`) o LTX I2V (`ltx23_i2v.json`) | WAN: 832×480, 49–81 frames, 10–24 pasos, CFG 3,5, shift 8, `uni_pc/simple` | WAN devuelve WebP animado; LTX devuelve MP4 con audio |
| Upscale/refinado 2× | SDXL UltimateSDUpscale (`upscale_sdxl.json`) | `4x-UltraSharp`, 512 tiles, denoise 0,2–0,35, `Half Tile` | evita costuras; bajar denoise si cambia identidad |
| Retoque regional | SDXL inpaint (`inpaint_sdxl.json`) | máscara blanca = regenerar, denoise 1.0, `grow_mask_by` 8 | el resto de la imagen se conserva |
| Quitar fondo | BiRefNet (`rmbg_cutout.json`) | `BiRefNet-general`, salida `Alpha` | PNG RGBA |
| Consistencia de personaje | mismo seed + mismo prompt + IPAdapter (`--style-reference`) + ControlNet pose/depth/canny | SDXL: `control_strength` 0,55–0,8; IPAdapter 0,25–0,5 | no mezclar familias |

Reglas prácticas de VRAM (16 GB):

- SDXL a 1024 y FLUX.2 Klein a 1024 caben cómodamente.
- FLUX.1 Dev y FLUX.2 Dev son más pesados (offload a RAM); bajar resolución o
  usar lotes de 1.
- LTX-2.3 22B fp8 va muy justo: ComfyUI descarga pesos a RAM. Para probar usar
  512×320, 25 frames y 8 pasos; subir después.
- Evitar trabajos simultáneos pesados; encolar o esperar a que `/queue` quede
  vacío.

---

## 5. Generar imágenes por la API de ComfyUI

El flujo es siempre el mismo:

```
(subir imagen base, opcional) → POST /prompt → GET /history/{id} → GET /view
```

1. **Subir imagen** (solo si el workflow la usa): `POST /upload/image`
   (`multipart/form-data`, campo `image`, opcional `overwrite=true` y
   `subfolder`). Respuesta: `{"name": "...", "subfolder": "...", "type": "input"}`.
   Sin `subfolder`, el nombre devuelto es el que se pone en `LoadImage.image`.
   Con `subfolder`, usar `"subfolder/name"`.
2. **Enviar workflow**: `POST /prompt` con
   `{"prompt": <workflow>, "client_id": "<id-libre>"}`. El workflow debe estar en
   **formato API** (`{"1": {"class_type": "...", "inputs": {...}}, ...}`), no en
   formato de grafo de UI. Respuesta: `prompt_id`; si hay error de validación
   devuelve HTTP 400 con `node_errors`.
3. **Esperar**: sondear `GET /history/{prompt_id}`. Termina cuando
   `status.completed` es cierto o hay `outputs`; falla si
   `status.status_str == "error"`.
4. **Descargar**: recorrer `outputs` y para cada archivo llamar a
   `GET /view?filename=...&subfolder=...&type=output`. En vídeo, los nodos
   `SaveVideo`/`SaveAnimatedWEBP` también exponen su archivo dentro de la lista
   `images` del nodo (con `animated: [true]`), no asumas `.png`.

### 5.1 Plantillas listas (formato API)

En `docs/workflows/api/` hay 14 plantillas exportadas desde
`tools/workflows.py`, con `index.json` que describe cada una y los campos que
se suelen editar. Regenerarlas: `python tools/export_workflows.py`.

| Plantilla | Uso | Campos clave (nodo.campo) |
|---|---|---|
| `sdxl_txt2img.json` | SDXL texto→imagen | `6.text`, `7.text`, `5.width/height`, `3.seed/steps/cfg/sampler_name/scheduler` |
| `illustrious_txt2img.json` | Illustrious XL (anime) | igual que SDXL (checkpoint en `4.ckpt_name`) |
| `flux1_txt2img.json` | FLUX.1 Dev | `4.text`, `6.guidance`, `7.width/height`, `8.seed/steps`, `10.filename_prefix` |
| `flux2_klein_txt2img.json` | FLUX.2 Klein texto→imagen | `6.text`, `12.width/height` y `16.width/height` (iguales), `13.noise_seed`, `16.steps`, `14.cfg` |
| `img2img_restore_sdxl.json` | Restauración SDXL con ControlNet tile | `12.image`, `6.text`, `7.text`, `14.width/height`, `3.denoise`, `26.strength` |
| `img2img_restore_sdxl_nocontrol.json` | Restauración SDXL sin ControlNet | `12.image`, `6.text`, `14.width/height`, `3.denoise` |
| `flux2_klein_edit.json` | Edición/restauración con referencia FLUX.2 | `1.image`, `6.text`, `2`, `12` y `16` `.width/height` (iguales), `13.noise_seed`, `16.steps`, `14.cfg` |
| `upscale_sdxl.json` | Upscale 2× por tiles | `30.image`, `6.text`, `32.upscale_by/denoise/steps/tile_width/tile_height` |
| `inpaint_sdxl.json` | Inpaint regional | `12.image`, `13.image` (máscara), `6.text`, `14.grow_mask_by` |
| `wan22_i2v.json` | WAN 2.2 imagen→vídeo (WebP) | `6.image`, `4.text`, `5.text`, `7.width/height/length`, `9.seed/steps/cfg`, `11.fps` |
| `ltx23_t2v.json` | LTX-2.3 texto→vídeo con audio (MP4) | `4.text`, `5.text`, `7.width/height/length` y `9.frames_number`, `14.noise_seed`, `13.steps`, `11.cfg` |
| `ltx23_i2v.json` | LTX-2.3 imagen→vídeo con audio (MP4) | `6.image`, `4.text`, `8.width/height/length` y `11.frames_number`, `16.noise_seed`, `15.steps`, `13.cfg` |
| `rmbg_cutout.json` | Quitar fondo | `1.image`, `2.model` |
| `pixel_art_doctor.json` | Detectar rejilla pixel art | `1.image`, `2.detection_threshold` |

Sustituye `__UPLOADED_FILE__` (y `__UPLOADED_MASK__`) por el nombre devuelto por
`/upload/image`. Los textos entre corchetes `[...]` de las plantillas de
restauración son placeholders: **descríbelos explícitamente** (sección 7).

### 5.2 Cliente Python mínimo (solo stdlib, multiplataforma)

```python
import json, time, urllib.request, urllib.parse, uuid
from pathlib import Path

BASE = "http://legion:8000"

def _req(path, data=None, headers=None, timeout=30):
    req = urllib.request.Request(BASE + path, data=data, headers=headers or {})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        body = r.read()
        ctype = r.headers.get("Content-Type", "")
    return json.loads(body) if "json" in ctype else body

def upload(path):
    p = Path(path)
    b = "----ia-boundary-" + uuid.uuid4().hex
    body = (
        f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{p.name}\"\r\n"
        "Content-Type: image/png\r\n\r\n").encode() + p.read_bytes() + (
        f"\r\n--{b}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n"
        f"--{b}--\r\n").encode()
    res = _req("/upload/image", body, {"Content-Type": f"multipart/form-data; boundary={b}"})
    return f"{res['subfolder']}/{res['name']}" if res.get("subfolder") else res["name"]

def submit(workflow):
    payload = json.dumps({"prompt": workflow, "client_id": str(uuid.uuid4())}).encode()
    return _req("/prompt", payload, {"Content-Type": "application/json"})["prompt_id"]

def wait(prompt_id, timeout=1800):
    end = time.time() + timeout
    while time.time() < end:
        hist = _req(f"/history/{prompt_id}")
        if prompt_id in hist:
            entry = hist[prompt_id]
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError(json.dumps(status)[:1000])
            if status.get("completed") or entry.get("outputs"):
                return entry
        time.sleep(2)
    raise TimeoutError(prompt_id)

def collect(entry):
    files = []
    for node in entry.get("outputs", {}).values():
        for key in ("images", "gifs", "videos"):
            for item in node.get(key, []) or []:
                files.append((item["filename"], item.get("subfolder", ""), item.get("type", "output")))
    return files

def download(filename, subfolder, type_, dest):
    q = urllib.parse.urlencode({"filename": filename, "subfolder": subfolder, "type": type_})
    Path(dest).write_bytes(_req("/view?" + q, timeout=120))

# Uso:
# wf = json.load(open("docs/workflows/api/flux2_klein_txt2img.json", encoding="utf-8"))
# wf["6"]["inputs"]["text"] = "un faro al atardecer, fotografía cinematográfica"
# pid = submit(wf); entry = wait(pid)
# for fn, sub, typ in collect(entry):
#     download(fn, sub, typ, f"salida_{fn}")
```

`curl` equivalente para enviar un payload guardado:

```bash
# payload.json = {"prompt": <contenido de la plantilla>, "client_id": "mi-ia"}
curl -s -X POST http://legion:8000/prompt \
  -H "Content-Type: application/json" --data-binary @payload.json
curl -s http://legion:8000/history/<prompt_id>
curl -s -o salida.png \
  "http://legion:8000/view?filename=<archivo>&subfolder=<subcarpeta>&type=output"
```

### 5.3 Prompts complejos: guía por familia

Estructura recomendada: **sujeto + acción + entorno + encuadre/cámara +
iluminación + estilo/material + restricciones**.

- **SDXL / Illustrious**: frases densas por conceptos, conceptos importantes al
  principio; funciona el prompt negativo. CFG 5,5–7,5; usar paréntesis de peso
  `(detalle:1.2)` con moderación. Ilustrious acepta tags tipo Danbooru
  (`masterpiece, best quality, ...`) y descripción natural.
- **FLUX.1 / FLUX.2**: párrafos en lenguaje natural, sin listas de tags; admite
  prompts largos; el negativo apenas influye (CFG 1.0 en FLUX.1, 1.0–1.5 en
  Klein). Describe explícitamente colores, ropa, texto y composición: si un
  rasgo no se nombra, el modelo puede cambiarlo (deriva de color documentada en
  `docs/04-uso.md`).
- **Seed**: fija `seed` para reproducir; para explorar variantes cambia solo la
  seed y conserva prompt/modelo. Anota checkpoint, LoRA, seed y workflow en tu
  propio registro; el manifest solo lo guarda el CLI del repo.
- **Texto en la imagen**: pedir carteles breves y legibles; indicar que el texto
  no se invente ni se corrija si es ilegible en una fuente dañada.
- **Lotes**: mejor 2–4 variantes con seeds distintas y revisión visual que un
  prompt gigante con contradicciones. Si el resultado no cumple, cambia modelo o
  plantilla antes de añadir más adjetivos.

Ejemplo SDXL complejo:

```
prompt: cinematic wide shot of a rainy cyberpunk market street at night, neon signs
in Japanese and English, a lone courier in a yellow raincoat walking toward camera,
reflections in puddles, volumetric fog, anamorphic lens flare, shallow depth of field,
teal and magenta palette, highly detailed, 35mm film grain
negative: blurry, low quality, watermark, text, deformed, extra limbs, oversaturated
```

---

## 6. Generar vídeo

### 6.1 Por API (plantillas incluidas)

- **LTX-2.3 texto→vídeo con audio**: `docs/workflows/api/ltx23_t2v.json`.
  Ajusta `4.text` (prompt cinematográfico en lenguaje natural, incluye sonido o
  ambiente si quieres que el audio lo acompañe), `7.width/height/length` y
  `9.frames_number` (múltiplos de 64; `length`/`frames_number` idealmente
  `8n+1`: 25, 49, 97, 121), `13.steps`
  (8 draft con LoRA distill; 20–30 calidad), `11.cfg` (1.0 con LoRA draft; 3.0
  calidad), `14.noise_seed`. Salida: MP4 H.264+AAC vía `SaveVideo`.
- **WAN 2.2 imagen→vídeo**: `docs/workflows/api/wan22_i2v.json`. Sube la imagen
  base y pon su nombre en `6.image`. Ajusta `4.text` (movimiento de cámara y
  acción), `7.width/height` (mismo aspecto que la fuente; 832×480 o 512×320),
  `7.length = 4*(frames-1)+1` (p. ej. 49 → 193; 13 → 49), `9.steps/cfg`
  (draft 8–10 pasos; calidad 20–24 con CFG 3,5), `11.fps`. Salida: WebP animado.
- **LTX-2.3 imagen→vídeo con audio**: `docs/workflows/api/ltx23_i2v.json`
  (misma estructura que T2V; usa `6.image` y `8.width/height/length`).

Recomendaciones: validar primero con una configuración pequeña (512×320,
25–49 frames, 8 pasos), revisar fotogramas y subir resolución/pasos. En WAN a
pocos pasos la cara/manos pueden deformarse; subir pasos o reducir movimiento.
En LTX el audio viene del propio modelo; la locución TTS va aparte.

Medido en Legion (2026-12-22):

- LTX-2.3 T2V 512×320, 25 frames, 8 pasos, CFG 1.0: ~51 s → MP4 1,04 s,
  H.264+AAC 24 fps; QA visual Ollama: coincide con el prompt, 92/100, sin
  artefactos gruesos.
- WAN 2.2 I2V 512×320, `length=49`, 8 pasos, CFG 3,5: ~24 s → WebP de 49
  frames; QA visual: coherente y sin artefactos, aunque con solo 8 pasos el
  sujeto puede cambiar de forma; usar 20–24 pasos para resultado final.

### 6.2 Pipeline completo de producción (solo en Legion)

Para guion → escenas → keyframes → clips → voz → música → subtítulos → MP4,
usar las herramientas locales del repo (necesitan shell/archivos en Legion):

```powershell
python tools\videogen.py new --slug mi-video --title "Mi vídeo" --voice es_ES-davefx-medium
python tools\videogen.py produce --project mi-video --scenes 4 --engine auto --music --subtitles
python tools\videogen.py clip --project mi-video --scene 2 --engine ltx-t2v --width 768 --height 512 --frames 121 --steps 8
```

Ver `docs/09-video-pipeline.md`, `docs/11-ltx-t2v-referencia.md` y
`docs/12-ejemplos-video.md`. Los proyectos quedan en `video/<slug>/`.

---

## 7. Regenerar imágenes muy deterioradas

El objetivo no es “pasar un filtro”, sino reconstruir con coherencia. La
herramienta principal es **FLUX.2 Klein edit** con un **prompt explícito**;
SDXL y el upscale son pasos de apoyo.

### 7.1 Diagnóstico previo

1. Guarda el original intacto; trabaja sobre copias.
2. Pide a un modelo de visión (Ollama `qwen3-vl` en Legion) una descripción de
   lo que aún se reconoce: sujeto, ropa, fondo, colores, texto. Si la fuente está
   tan dañada que ni la visión ni el dueño reconocen el contenido, **no confíes
   en la referencia latente**: describe explícitamente lo que debe haber
   (pregunta al dueño o usa una descripción de la escena).
3. Limpia el polvo/rayas más evidentes **antes** de la IA si es posible (filtro
   de mediana/desenfoque selectivo, clonado o máscara). Prueba realizada: polvo
   blanco y motas se conservaron como “detalles” en la salida si la referencia
   los contiene; la IA puede confundir daño con intención.

### 7.2 Receta recomendada según el daño

| Situación | Ruta | Parámetros |
|---|---|---|
| **Muy deteriorada / irreconocible** (ruido extremo, bloques JPEG, rayas, baja resolución) | `flux2_klein_edit.json` con prompt explícito (describir sujeto/ropa/fondo/colores y ordenar eliminar ruido, grano, polvo, rayas, bloques) | 1024 px lado largo (múltiplo de 16), 12 pasos, CFG 1,25, `upscale_method=lanczos`, seed fija; si aún queda ruido, probar `flux2_klein_txt2img` con la misma descripción o SDXL sin ControlNet con denoise 0,65–0,7 |
| **Daño moderado** (borrosa, compresión, manchas, color apagado, sujeto reconocible) | `flux2_klein_edit.json` o `img2img_restore_sdxl_nocontrol.json` | Flux2: 8–12 pasos; SDXL: denoise 0,45–0,6, CFG 5,5, 30 pasos |
| **Solo pequeña pérdida de nitidez / baja resolución** | `flux2_klein_edit.json` a resolución final y después `upscale_sdxl.json` | upscale 2×, denoise 0,2–0,3, `Half Tile`, tiles 512 |
| **Hay que conservar estructura/geometría fina sí o sí** | `img2img_restore_sdxl.json` (ControlNet tile) + denoise 0,4–0,55 | **Solo daño leve**: con ruido/bloques fuertes el ControlNet tile los fija y los reproduce (comprobado) |
| **Retoques locales** (cara, manos, texto, zona concreta) | `inpaint_sdxl.json` con máscara blanca en la zona a regenerar | denoise 1.0; describir solo esa zona; `grow_mask_by` 8–16 |

En las plantillas FLUX.2, al cambiar de tamaño actualiza **a la vez** los nodos
`2` (ImageScale), `12` (EmptyFlux2LatentImage) y `16` (Flux2Scheduler) con el
mismo `width`/`height`; en LTX actualiza también `frames_number` junto a
`length`.

**Prompt de restauración (inglés, sustituir los corchetes):**

```
Repaint this reference as a clean, detailed, high quality photograph of
[describe the subject, clothing, setting and colors explicitly]. Preserve the
composition, framing and main subject. Completely eliminate noise, grain, dust,
scratches, cracks, stains, blur and JPEG block artifacts. Reconstruct missing
detail, recover crisp edges and natural textures, consistent lighting. Keep any
text or lettering as in the source without inventing words.
```

Cuanto más específico el color/identidad (“violet eyes, golden curly hair, white
ruffled blouse, dark navy background”), menos deriva. Nombra lo que **no** debe
pasar (“remove white dust specks”, “no scratches”, “do not change the background”).

### 7.3 Recetas CLI en Legion (con manifiesto y QA)

```powershell
# Restauración automática con FLUX.2 + contexto de visión Ollama (buena si el sujeto se reconoce)
& "C:\Users\dvdjg\Documents\ComfyUI\.venv\Scripts\python.exe" tools\assetgen.py flux2-edit `
  --reference "C:\ruta\foto_danada.png" `
  --output-dir "C:\ruta\salida" --output-name foto-restaurada `
  --max-edge 1024 --steps 12 --cfg 1.25 --seed 12345 `
  --instruction "elimina ruido, rayas, polvo y bloques JPEG; describe el sujeto con detalle si no se reconoce"
```

`flux2-edit` guarda `__raw.png`, manifiesto y análisis de Ollama; admite
`--vision-variation v5-fine|v15-balanced|v16-painterly|minimal` y
`--use-sam-context` (SAM3 opcional). Si la imagen está destruida, el perfil
automático puede devolver `uncertain` y conservar el ruido: en ese caso usa la
plantilla API con prompt explícito o pasa `--instruction` con la descripción.

```powershell
# Alternativa SDXL img2img sin ControlNet + auto-prompt Ollama + upscale posterior
& "C:\Users\dvdjg\Documents\ComfyUI\.venv\Scripts\python.exe" tools\assetgen.py image `
  --reference "C:\ruta\foto_danada.png" --prompt "mejora esta imagen" --auto-prompt `
  --enhance-style photorealistic --gen-size 1024x640 --denoise 0.6 `
  --no-structure-control --steps 30 --cfg 5.5 --seed 42 `
  --upscale 2 --upscale-denoise 0.25 --qa
```

Para lotes: `tools/refine_batch.py` (ver `docs/04-uso.md`). Para
restauración masiva conviene estandarizar tamaño, prompt y seed base, y revisar
con Ollama + inspección visual.

### 7.4 Evidencia de las pruebas (para calibrar expectativas)

Probado el 2026-12-22 con una pintura de retrato (1600×1000) degradada
artificialmente; artefactos en `%TEMP%\opencode\comfy_lan\`:

| Prueba | Resultado |
|---|---|
| FLUX.2 Klein txt2img 768×768, 20 pasos | ~27 s; QA Ollama 95/100; cumple el prompt |
| Daño extremo (128×80, ruido, JPEG q6, rayas, polvo) + `flux2_klein_edit` con prompt genérico | conserva composición/colores pero **mantiene el ruido** (QA 75, `still_has_artifacts=true`) |
| Mismo daño extremo + `flux2_klein_edit` con descripción explícita del sujeto y orden de eliminar artefactos | ~28–30 s; resultado limpio, sujeto/composición/paleta conservados → **ruta recomendada** |
| Mismo daño extremo + SDXL sin ControlNet, denoise 0,7, prompt explícito | ~14 s; limpio pero deriva fondo y color de ojos → alternativa, revisar identidad |
| Mismo daño extremo + SDXL ControlNet tile (strength 0,45, denoise 0,45) | ~13 s; **reproduce el ruido/bloques** → solo daño leve |
| Daño moderado (400×250, blur, polvo, JPEG q28) + `flux2-edit` automático (Ollama) | recupera composición y estilo; las motas blancas se conservan como marcas → limpiar polvo antes o pedir eliminarlo explícitamente |
| Vídeo WAN 2.2 I2V 512×320 ×49 frames, 8 pasos | ~24 s; WebP coherente, 95/100 Ollama, caras pueden deformarse a pocos pasos |
| Vídeo LTX-2.3 T2V 512×320 ×25 frames, 8 pasos | ~51 s; MP4 H.264+AAC 24 fps, QA 92/100, sin artefactos gruesos |

Conclusión: para fuentes **muy** deterioradas, la clave es **descripción
explícita + FLUX.2 Klein edit** (o txt2img si la referencia solo estorba),
limpiar polvo/rayas antes y hacer QA visual comparando original/dañada/salida.

---

## 8. Administración

### 8.1 Cola, historial y memoria (API)

```bash
curl -s http://legion:8000/queue
curl -s http://legion:8000/history?max_items=20
# Interrumpir el trabajo en curso (opcionalmente uno concreto)
curl -s -X POST http://legion:8000/interrupt -H "Content-Type: application/json" -d '{}'
curl -s -X POST http://legion:8000/interrupt -H "Content-Type: application/json" -d '{"prompt_id":"<id>"}'
# Vaciar la cola pendiente
curl -s -X POST http://legion:8000/queue -H "Content-Type: application/json" -d '{"clear":true}'
# Borrar historial (todo o ids concretos)
curl -s -X POST http://legion:8000/history -H "Content-Type: application/json" -d '{"clear":true}'
curl -s -X POST http://legion:8000/history -H "Content-Type: application/json" -d '{"delete":["<id>"]}'
# Liberar VRAM / modelos cargados
curl -s -X POST http://legion:8000/free -H "Content-Type: application/json" -d '{"unload_models":true,"free_memory":true}'
```

En PowerShell, usar `Invoke-RestMethod -Method Post -ContentType 'application/json' -Body '{"clear":true}'`.
Antes de trabajos grandes o cambios de modelo, mirar `/queue` y `/system_stats`
(`vram_free`); `/free` ayuda a evitar OOM.

### 8.2 Archivos y salidas

- Entradas subidas: `C:\Users\dvdjg\Documents\ComfyUI\input\`.
- Salidas: `C:\Users\dvdjg\Documents\ComfyUI\output\` (prefijos `lan/...` en las
  plantillas; `assetgen`/`videogen` usan `assets/` o `video/` del repo).
- Historial y BD: `C:\Users\dvdjg\Documents\ComfyUI\user\`.
- Log: `C:\Users\dvdjg\Documents\ComfyUI\user\comfyui_8000.log`.

### 8.3 Instalar modelos, LoRAs, nodos y presets (en Legion)

1. Copiar el archivo a la carpeta correcta de `models/` o descargarlo con
   `python tools\fetch_model.py ...` (ver `docs/04-uso.md`). Para LoRAs,
   respetar la arquitectura.
2. Reiniciar ComfyUI: **Parar ComfyUI** → **Arrancar ComfyUI** (o
   `scripts\stop_comfyui.ps1` / `scripts\start_comfyui.ps1`).
3. Verificar con `curl http://legion:8000/models/<carpeta>` o
   `python tools\assetgen.py models`.
4. Presets nuevos: editar `config/presets.json` (imagen) o
   `config/video_presets.json` (vídeo); no hace falta tocar código para añadir
   una entrada.
5. Nodos personalizados: `scripts\setup_comfyui.ps1` (idempotente) o
   ComfyUI-Manager **desde Legion**. Endpoints Manager útiles de solo lectura:
   `GET /v2/manager/version`, `GET /v2/customnode/installed`,
   `GET /v2/manager/queue/status`. Las acciones de instalación/cambio
   (`/v2/manager/queue/...`, `/v2/customnode/install/...`) están restringidas
   para clientes remotos porque el servidor escucha fuera de loopback
   (`security_level=normal`, `network_mode=public` en
   `user\__manager\config.ini`). No intentar instalar nodos por LAN.

### 8.4 Límites y buenas prácticas

- No hay autenticación; no reenviar el puerto 8000 desde el router.
- Un trabajo pesado a la vez; comprobar `/queue` antes de lanzar otro.
- No borrar archivos de `output/` o `input/` mientras haya trabajos en cola.
- Respetar licencias de checkpoints/LoRAs y la normativa aplicable; el
  contenido generado es responsabilidad de quien lo solicita.

---

## 9. Problemas frecuentes

| Síntoma | Causa probable | Solución |
|---|---|---|
| `curl` no conecta / timeout | ComfyUI parado, IP cambiada o máquina apagada | Pedir **Arrancar ComfyUI** en Legion; `ping legion`; usar `192.168.1.136` |
| `legion` no resuelve pero la IP sí | Linux/macOS/WSL sin NetBIOS/LLMNR | Usar IP o añadir `192.168.1.136 legion` a `/etc/hosts` |
| `curl` a IP falla desde otra máquina | Firewall / perfil de red público / subred distinta | Ejecutar `scripts\setup_comfyui_firewall.ps1` en Legion; estar en `192.168.1.0/24` y perfil `Private` |
| HTTP 400 `prompt_outputs_failed_validation` | Nombre de modelo/LoRA incorrecto o campo de nodo inválido | Leer `node_errors`; consultar `/models/<carpeta>` y `/object_info/<Nodo>`; usar mayúsculas/guiones exactos |
| `Invalid image file` en `LoadImage` | Nombre no coincide con el devuelto por `/upload/image` o incluye subcarpeta mal | Subir sin `subfolder` o usar `subcarpeta/nombre` |
| Respuesta 404 en `/view` | `filename`/`subfolder`/`type` erróneos | Sacar los valores exactos de `/history/{prompt_id}` → `outputs` |
| OOM / se queda sin VRAM | Resolución, frames o pasos altos; otro trabajo en cola | Bajar resolución/frames/pasos; `/free`; mirar `/system_stats` y `/queue` |
| LoRA incompatible | LoRA de otra familia (SDXL vs Flux) | Usar solo LoRA de la arquitectura del checkpoint/UNET |
| Manager devuelve 403 desde la LAN | Restricción por `--listen` no loopback | Administrar en Legion o cambiar configuración localmente |
| El vídeo LTX tarda mucho | 22B fp8 con offload a RAM | Usar 512×320, 25 frames, 8 pasos para probar; subir después |
| La restauración conserva ruido/polvo | Referencia latente manda; prompt genérico | Prompt explícito con sujeto/colores + “eliminate noise/scratches/dust”; limpiar polvo antes; subir denoise o usar txt2img |

---

## 10. Checklist rápido para otra IA

1. `curl http://legion:8000/system_stats` (o IP) → debe ser 200; si no,
   diagnosticar.
2. `python tools/lan_access_check.py --url http://legion:8000` → `OK`.
3. Consultar `/models/<carpeta>` y `/object_info/<Nodo>` si se va a cambiar
   modelo/nodo.
4. Elegir plantilla de `docs/workflows/api/` y editar solo los campos de la
   tabla de la sección 5.1.
5. Si hay imagen base: `POST /upload/image` y poner el nombre en el nodo
   `LoadImage`.
6. Enviar a `/prompt`, sondear `/history/{id}`, descargar por `/view`.
7. Revisar la salida (idealmente con visión Ollama) antes de darla por válida;
   para vídeo/animación revisar varios fotogramas, no solo uno.
8. Registrar modelo, workflow, prompt, seed y parámetros usados.
