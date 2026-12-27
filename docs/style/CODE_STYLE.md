# Guía de estilo y contratos — Real Politics

## Principio anti-extrapolación

Ninguna IA debe deducir el comportamiento de una función, clase, campo exportado o constante por su nombre. Los contratos públicos se documentan en el propio código y en los documentos de diseño; lo que no está definido en el repo no se inventa.

El contrato mínimo obligatorio se aplica a **clases públicas** (`class_name` en GDScript, `GDCLASS`/clases de cabecera en C++) y a **APIs de frontera** (métodos expuestos a Godot, contratos JSON con LLM, recursos exportados y datos que cruzan C++/GDScript/red). Los helpers privados solo llevan comentario si su efecto, límites o hilos no son obvios.

## Estructura real del repositorio

No crear `src_cpp/` ni `godot_project/` en la raíz: la estructura equivalente ya existe y se mantiene.

| Propuesta genérica | Ruta real en este repo |
|---|---|
| `src_cpp/` (GDExtension C++23) | `games/retro_rpg/godot-projects/real-politics/gdextension/` (`src/`, `tests/`) |
| `godot_project/` | `games/retro_rpg/godot-projects/real-politics/` (`scenes/`, `scripts/`, `addons/`, `tests/`) |
| `assets_src/` | `games/retro_rpg/assets_src/` (fuentes `.blend`, workflows ComfyUI, scripts de exportación) |
| assets importados | `games/retro_rpg/godot-projects/real-politics/assets/` |
| `tools/` | `scripts/tools/` (tools paramétricos reutilizables; índice en `docs/tools/README.md`) |
| `docs/style/` | `docs/style/` en la raíz |
| Lore | `games/retro_rpg/{world,characters,quests,mechanics,templates}/` |
| Skills locales | `.opencode/skills/` |

## C++23

- **Clases/structs/enums**: `PascalCase` (`NativeLogger`, `JsonlLogger`).
- **Métodos, funciones libres y variables locales**: `snake_case`.
- **Constantes de compilación**: `kPascalCase` (`kMaxDialogueLength`).
- **Variables estáticas/globales**: prefijo `s_` y globales `g_` explícito; evitar globales mutables.
- **Miembros privados**: sufijo `_` (`logger_`, `last_error_`).
- **Tipos y cabeceras**: usar `std::string` en API pura C++ y `godot::String` en la frontera Godot; convertir en un único punto (`to_utf8`).
- **Estándar**: C++23. En MSVC se usa `/std:c++23` con toolset 14.52+ y `/std:c++latest` como fallback en 14.51; en Clang/GCC `-std=c++23`. `native_core.cpp` exige `_MSVC_LANG`/`__cplusplus >= 202302L`.
- **Errores**: devolver `false`/valor vacío y guardar `last_error` en APIs de runtime; no lanzar excepciones a través de la frontera Godot.
- **Hilos**: documentar si una API es síncrona, thread-safe o debe llamarse desde el hilo principal. El logger es thread-safe; `NativeLlamaBackend::generate` es síncrono.
- **Memoria**: preferir RAII (`std::unique_ptr`, `std::vector`); documentar propiedad en cabeceras que devuelvan/retengan punteros.

Cabecera de contrato obligatoria para clases (antes de la clase, en bloque `/** ... */`):

```cpp
/**
 * Para qué sirve: <responsabilidad única>.
 * Quién la usa: <módulos/sistemas consumidores>.
 * Necesita: <dependencias, invariantes, ciclo de vida>.
 * No hace: <límites explícitos; p. ej. no muta world_truth>.
 */
```

Para métodos públicos nuevos de frontera (GDExtension, LLM, persistencia) documentar además: `Propósito`, `Quién la llama`, `Parámetros` (tipo, rango, unidades, vacío/null), `Límites/precondiciones`, `Retorno`, `Errores/fallback` y `Efectos secundarios` (estado, JSONL, red, hilo). Para constantes no obvias (clamps, presupuestos de RAM, flags): `Qué representa`, `Rango/unidad` y `Motivo del valor`.

## GDScript (Godot 4)

- **Tipado estático obligatorio** en variables, parámetros y retornos de APIs públicas (`var count: int`, `func run(profile: CharacterProfile) -> Dictionary`).
- **Clases**: `PascalCase` (`CharacterProfile`), `class_name` global.
- **Funciones, variables, señales y archivos**: `snake_case`.
- **Constantes**: `UPPER_SNAKE_CASE` (`MAX_ACTIONS`, `EMOTION_KEYS`), como ya usa el proyecto.
- **Contrato de clase obligatorio** en comentarios `##` tras `extends` (lo muestra el editor y lo valida `scripts/validate_style.py`):

```gdscript
class_name ExampleClass
extends RefCounted
## Para qué sirve: <responsabilidad>.
## Quién la usa: <consumidores>.
## Necesita: <dependencias/invariantes>.
## Límites: <qué no hace>.
```

- No usar `Dictionary` sin esquema para contratos entre C++/LLM/GDScript: usar un `Resource` tipado (`CharacterProfile`, `MemoryItem`, etc.) o un validador explícito en `AgentDecisionCycle`/`DirectorAgent`/adaptador nativo. El contrato JSON de LLM está en `.opencode/skills/npc-memory-contract/SKILL.md` y `arquitectura_ia_simulacion.md`.
- Toda mutación de estado social debe pasar por validación y `clamp`; el LLM nunca muta `world_truth` ni `CharacterProfile` directamente.

## Lore / Markdown + YAML

- Mantener frontmatter YAML según `games/retro_rpg/templates/template_npc.md`.
- Separar siempre **verdad objetiva** (`world/history_timeline/timeline_eventos.md`, `objective_history`) de **memoria subjetiva** (`subjective_memory`, `perceived_truth`, `autoengaño`). El motor no debe reconciliar contradicciones subjetivas como errores.
- Enlaces Obsidian `[[...]]`; los cambios de trama consolidada se documentan en `games/retro_rpg/docs/decisions/`.

## Commits y trazabilidad

- Formato Conventional Commits: `feat|fix|docs|chore|refactor|test|build|ci(scope): resumen`, con alcance real (`cpp`, `godot`, `deploy`, `docs`, `skills`, etc.). Ver `git log`.
- Ejecutar `scripts/run_tests.ps1`/`.sh` y `scripts/validate_style.py` antes de commitear.
- **No usar `--no-verify`** para saltarse hooks. No crear hooks `post-commit` que hagan `git commit` automáticamente (bucles y artefactos); el commit se hace explícitamente tras pasar validaciones.
- No versionar binarios de compilación (`gdextension/bin`, `_build`, `builds`), modelos `*.gguf`, APK/AAB ni secretos.
- Los cambios en la guía de estilo se documentan en `docs/style/` y se enlazan desde `AGENTS.md`/`dev/HANDOFF.md`.

## Validación automática

- `scripts/validate_style.py` (Python 3, sin dependencias): valida contratos de clase en `scripts/**/*.gd` y `gdextension/src/*.h`, nombres de assets en `assets_src/`, `assets/`, `scenes/`, `shaders/` y `audio/`, y bloquea artefactos binarios/modelos prohibidos en el árbol de trabajo.
- Hook local `.githooks/pre-commit` que ejecuta el validador. Activar una vez por clon:
  `git config core.hooksPath .githooks`.
- CI: `.github/workflows/phase0.yml` ejecuta `python scripts/validate_style.py` antes de los tests.
- Excepciones legacy permitidas por el validador: `scenes/main.tscn`, `scripts/main.gd` y `icon.svg` (se conservan para no romper la escena de humo; los assets nuevos usan la convención de `ASSET_NAMING.md`).
