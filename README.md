# Low Life

Jogo **life sim 3D low poly** para PC (nome provisório), feito em **Godot 4**.

Inspiração de gameplay: Tomodachi Life + The Sims 4. Direção visual do protótipo: **híbrido chibi limpo + face expressiva** (primitivas + bodies glTF; ver seção Arte).

## Requisitos

| Item | Versão |
|---|---|
| **Godot** | **4.8-stable** (exato: `4.8.stable`) |
| SO | Windows / Linux / macOS |
| GPU | Qualquer com suporte ao renderer Forward+ |

Baixe o editor em: [Godot 4.8-stable](https://godotengine.org/download/archive/4.8-stable/)

> Use exatamente **4.8-stable**. Outras versões 4.x podem abrir o projeto, mas o protótipo foi validado nesta versão.

## Como clonar e abrir

```bash
git clone https://github.com/GabQuart/low-life.git
cd low-life
```

1. Abra o **Godot 4.8**.
2. Em **Importar**, escolha o arquivo `project.godot` na raiz do repositório (não abra uma pasta vazia).
3. Clique em **Import & Edit** (importe os `.gltf` em `assets/characters/bodies/`).
4. Pressione **F5** (ou o botão Play) para rodar a cena principal `scenes/boot/Main.tscn`.

### Linha de comando (Linux / CI)

```bash
godot --path .                     # abre / roda conforme config
godot --path . --quit-after 3      # sobe a cena e sai (smoke; headless auto-confirma o creator)
godot --headless --path . -s res://tests/run_tests.gd
```

## Controles (protótipo)

| Controle | Ação |
|---|---|
| **Creator** | Ciclar **corpo** / cabelo / cor / olhos / pele / roupa; traços; **Sortear (R)**; **Entrar na casa** |
| **Clique esquerdo** no chão | Seu Sim anda até o ponto |
| **Clique esquerdo** em um objeto | Enfileira a ação principal (comer, dormir, etc.) |
| **Clique esquerdo** em um NPC | Abre o menu social (assuntos de conversa) |
| **Botão direito** + arrastar | Órbita da câmera |
| **Botão do meio** + arrastar | Pan da câmera |
| **Scroll** | Zoom |
| **X** | Cancela a ação do **meio** da fila (se houver ≥ 3) |

Objetos no cômodo: geladeira, cama, sofá, TV, pia.

NPCs aleatórios (quantidade em `data/world/spawn_config.json`) usam o mesmo gerador com seed e Utility AI. A fila do jogador no seu Sim sempre manda. NPCs também podem **conversar entre si** quando a necessidade Social está baixa.

## Como usar o creator

1. Ao abrir, o painel **Creator** aparece; o boneco no cômodo é preview ao vivo.
2. Ajuste **corpo** (primitivas ou glTF completo), cabelo, olhos, pele, roupa, nome e até **3 traços**.
3. **Sortear (R)** gera aparência/nome/traços a partir do catálogo + assets (seed exibida).
4. **Entrar na casa** — HUD liga; NPCs aleatórios passam a agir sozinhos.

Dados: `data/catalog/*`, `data/traits/*`, `assets/characters/**`. Novos `.gltf`+`.json` em `assets/characters/bodies/` entram no pool sem mudar código.

## Animações

Mapa em `data/animations/action_anim_map.json` (ação → clip + pose).

| Situação | Clip |
|---|---|
| Idle / Walk / Run | clips do glTF (`Idle`, `Walk`, `Run`) |
| Reação ao concluir | `Wave` (ou procedural `react`) |
| Comer / TV / pia | `Idle_Hold` / `Yes` + pose em pé (**aguarda clip dedicado**) |
| Sentar / dormir | `Idle` + pose procedural no sofá/cama (**aguarda clip dedicado**) |
| Conversar | `Talk` / fallback `Wave` + pose em pé + balões de fala |

Trocar para Mixamo/outros clips = editar o JSON, sem mexer na lógica do `SimController`.

## Social e amizade (E6)

Dados em `data/social/`:

| Arquivo | Conteúdo |
|---|---|
| `topics.json` | Assuntos (clima, comida, trabalho, piadas, fofoca, hobbies, sonhos, elogio, flerte) com falas PT-BR, efeitos de necessidade, afinidade por traço |
| `friendship.json` | Níveis (Desconhecido → Conhecido → Amigo → Melhor amigo), decaimento, cooldown |

Fluxo do jogador: clicar no NPC → escolher assunto → Sim anda até perto → os dois se viram → balões + animação → resultado (boa/neutra/ruim) altera amizade e Social.

Painel **Amigos** (canto superior direito) mostra nível + barra de progresso; sobe de nível com feedback visual. `RelationshipStore` é serializável (`to_dictionary` / `from_dictionary`) para o save futuro (E10). Sinais no `EventBus`: `conversation_*`, `friendship_changed`, `friendship_level_changed`.

## O que este protótipo cobre

| Etapa | Status |
|---|---|
| **E0–E3** | Bootstrap, andante, necessidades, fila |
| **E4 — Creator v0** | Nome, corpo/slots, traços, sorteio |
| **E5 — Autônomo** | Utility AI em N NPCs aleatórios |
| **E6 — Social** | Conversas, amizade, UI, NPCs autônomos conversando |
| **NPCs + assets** | Gerador com seed, scan de `assets/characters/`, bodies glTF |
| **Animações** | Clips glTF + poses procedurais mapeadas em dados |

Ainda não: eventos (E7), carreira (E8), build (E9), save/load (E10).

## Estrutura do projeto

```text
res://
  project.godot
  data/                 # SÓ DADOS (JSON) — needs, interactions, traits, social/, appearance, names, spawn, anim map, art/palette
  assets/
    shaders/            # toon flat + outline hull
    characters/         # bodies glTF + slots (escaneados automaticamente)
  src/
    art/                # ArtPalette, TextureBaker, ArtMaterials
    core/               # EventBus, GameClock, DataRegistry (autoloads)
    sim/                # NeedSystem, ActionQueue, SimController
    social/             # RelationshipStore, ConversationResolver, SocialDirector, TopicDef
    cas/                # Appearance, Generator, AssetCatalog, Traits, Profile
    ai/                 # UtilityBrain, ActionCandidate
    world/              # cômodo, personagem (slots + glTF), animator, câmera, props, SpeechBubble
    ui/                 # NeedsHUD, CreatorUI, SocialMenu, FriendsPanel
  scenes/boot/Main.tscn # cena jogável (creator → lote)
  tests/                # runner headless + suites
  tools/                # capture_screenshot, bake_art_textures
```

Fluxo: **Data → Systems → Scene nodes → UI**

## Testes headless

```bash
godot --headless --path . -s res://tests/run_tests.gd
```

Cobre necessidades, fila, catálogo/assets, gerador (mesma seed), 4 glTF bodies + AnimationPlayer Idle/Walk, mapa de animações, E2E facing/ações, **social** (níveis, afinidade, cooldown, decaimento).

Smoke social da Main:

```bash
godot --headless --path . -s res://tests/smoke_main_social.gd
```

### O que só valida no editor

- Escala/orientação (−Z) e pivô dos glTF no cômodo
- Preview do creator ao trocar corpo / Sortear
- Clips Idle/Walk/Wave e poses de sentar/dormir visualmente
- Menu social, balões de fala e flash de amizade
- Conflito visual atlas PBR × toon/outline — **não alteramos materiais dos glTF aqui**
- Feel de câmera, highlight, HUD

## Arte (direção híbrida)

Paleta, shaders e texturas pixeladas vivem fora da lógica de sim (`src/sim` não é tocado).

| Peça | Onde |
|---|---|
| **Paleta única** | `data/art/palette.json` — cores do mundo, móveis, personagem e parâmetros toon/outline |
| **Shaders** | `assets/shaders/toon_flat.gdshader` (2 bandas) e `assets/shaders/outline_hull.gdshader` (contorno fino estilo hand-drawn) |
| **Texturas geradas** | `src/art/texture_baker.gd` — piso, parede, madeira, tecido, metal e **rosto expressivo** (olhos grandes, blush, boca) em low-res + nearest |
| **Materiais** | `src/art/art_materials.gd` — aplica toon + outline; face usa atlas nearest sem hull no quad |
| **Ligação mínima** | `PrimitiveFactory`, `RoomBuilder`, `ChibiCharacter`, `scenes/boot/main.gd` (luz/ambiente) |

Estilo alvo (GDD): corpo/cenário chibi limpo com outline + rosto mais expressivo inspirado em textura PS1, sem jitter pesado. Slots CAS (`SlotHair`, `SlotFace`, …) e `art_params` permitem a arte iterar sem mudar a lógica. Frente do personagem: **−Z**.

```bash
# Exportar PNGs das texturas geradas (opcional)
godot --headless --path . -s res://tools/bake_art_textures.gd -- --out=/tmp/low-life-art
```

### O que validar no editor (arte)

- Leitura do contorno em ângulos extremos da órbita
- Proximidade do cartão facial (nearest) vs. aliasing
- Conforto da iluminação sol + fill em monitores diferentes

## Créditos de assets

| Pacote | Caminho | Notas |
|---|---|---|
| Personagens Female/Male 1–2 (glTF + atlas) | `assets/characters/bodies/` | **Licença a confirmar pelo usuário** (provável CC0). Não afirmar CC0 até o usuário validar a origem. |
| Primitivas / texturas / shaders | `PrimitiveFactory`, `TextureBaker`, `assets/shaders/` | Código e arte gerada no projeto |

Os glTF usam material PBR + atlas embutido; este código só instancia a cena e toca `AnimationPlayer`, sem editar materiais (compatível com toon/outline do PR de arte nas primitivas).

## Próximos passos (roadmap)

1. **E7** — Eventos espontâneos  
2. Clips dedicados para comer/dormir/sentar/conversar (ou Mixamo)  
3. **E10** — Save/load (já serializa amizades)  
4. E8→E11 conforme o GDD  

## Créditos

Design e roadmap: documento do projeto Life Sim.  
Engine: [Godot Engine](https://godotengine.org/) (MIT).
