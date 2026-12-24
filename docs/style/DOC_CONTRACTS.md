# Plantillas de contratos de documentación

## Clase C++ (`gdextension/src/*.h`)

```cpp
/**
 * Para qué sirve: ...
 * Quién la usa: ...
 * Necesita: ...
 * No hace: ...
 */
class Example final : public godot::RefCounted {
```

## Método/función C++ de frontera (nuevos o modificados)

```cpp
/**
 * Propósito: ...
 * Quién la llama: ...
 * Parámetros: <nombre> (tipo) rango/unidades; admite vacío/null?
 * Límites: <precondiciones/invariantes>
 * Retorno: ...
 * Errores/fallback: ...
 * Efectos secundarios: <estado, JSONL, hilos, red>
 */
```

## Constante/global/estática C++

```cpp
/**
 * Qué representa: ...
 * Quién la lee/escribe: ...
 * Rango/unidad: ...
 * Motivo del valor: ...
 */
inline constexpr int kMaxTokens = 192;
```

## Clase GDScript

```gdscript
class_name ExampleClass
extends Resource
## Para qué sirve: ...
## Quién la usa: ...
## Necesita: ...
## Límites: ...
```

## Método GDScript de frontera (nuevos o modificados)

```gdscript
## Propósito: ...
## Quién la llama: ...
## Parámetros: ...
## Límites: ...
## Retorno: ...
## Errores/fallback: ...
## Efectos secundarios: ...
func example(input: Dictionary) -> Dictionary:
```

## Contrato JSON con LLM

No definirlo solo en un prompt: mantener el esquema y los límites en `.opencode/skills/npc-memory-contract/SKILL.md`, en `AgentDecisionCycle`/`DirectorAgent` y en `arquitectura_ia_simulacion.md`; validar y aplicar `clamp` antes de mutar estado.

## Alcance de la validación automática

`scripts/validate_style.py` comprueba actualmente:

- Que toda clase GDScript con `class_name` tenga bloque `##` con `Para qué sirve`, `Quién la usa`, `Necesita` y `Límites`.
- Que toda clase en cabeceras de `gdextension/src` tenga bloque `/** */` con `Para qué sirve`, `Quién la usa`, `Necesita` y `No hace`.
- Nombres de assets y artefactos prohibidos.

Los contratos de método se exigen en revisiones y en nuevas APIs de frontera; se ampliará el validador cuando el código existente se haya documentado sin ruido innecesario.
