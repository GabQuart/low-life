# Assets de personagem

O registro escaneia estas pastas e inclui peças/bodies no creator e no gerador **sem mudar código**.

```text
assets/characters/
  bodies/     # personagem completo (.gltf/.glb + .json) — mesh única rigada
  hair/       # peças modulares (opcional)
  eyes/
  skin/
  clothes/
```

## Body completo (glTF)

Inclua `Nome.gltf` + `Nome.json`:

```json
{
  "id": "body_female_1",
  "display_name": "Female 1",
  "slot": "body",
  "tags": ["full", "female"],
  "mesh_path": "res://assets/characters/bodies/Character_Female_1.gltf",
  "default_scale": 0.55,
  "facing_yaw_degrees": 0,
  "tint_strength": 0.15
}
```

Pacote atual: `Character_Female_1/2`, `Character_Male_1/2` (18 clips: Idle, Walk, Run, Wave, Yes, No, …).

## Peças modulares

`.json` com `slot`: `hair` | `eyes` | `skin` | `clothes`. Sem malha → fallback de primitivas.

## Integração com arte (PR toon/outline)

Os glTF trazem material PBR + atlas embutido. O protótipo **não altera** esses materiais. Se o PR de arte usar toon/outline, será preciso um passo de integração (substituir/adaptar material) — documentado no README do projeto.
