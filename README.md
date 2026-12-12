# Low Life

Jogo **life sim 3D low poly** para PC (nome provisório), feito em **Godot 4**.

Inspiração de gameplay: Tomodachi Life + The Sims 4. Direção visual do protótipo: **híbrido chibi limpo + face expressiva** (ver seção Arte).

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
3. Clique em **Import & Edit**.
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
| **Creator** (tela inicial) | Ciclar cabelo / cor / olhos / pele / roupa; marcar até 3 traços; digitar nome; **Entrar na casa** |
| **Clique esquerdo** no chão | Seu Sim anda até o ponto |
| **Clique esquerdo** em um objeto | Enfileira a ação principal (comer, dormir, etc.) |
| **Botão direito** + arrastar | Órbita da câmera |
| **Botão do meio** + arrastar | Pan da câmera |
| **Scroll** | Zoom |
| **X** | Cancela a ação do **meio** da fila (se houver ≥ 3) |

Objetos no cômodo: geladeira, cama, sofá, TV, pia.

O segundo personagem (**Lila**) age sozinho pela Utility AI quando a fila dele está vazia. A fila do jogador no seu Sim sempre manda; a IA não controla o Sim criado no creator.

## Como usar o creator

1. Ao abrir o jogo, o painel **Creator** aparece à esquerda; o boneco no cômodo é o preview ao vivo.
2. Ajuste **nome**, **cabelo**, **cor do cabelo**, **olhos**, **pele**, **roupa**.
3. Marque até **3 traços** (Extrovertido, Preguiçoso, Criativo, Rabugento, Romântico). Traços mudam pesos da IA e o decaimento de necessidades.
4. Clique em **Entrar na casa** — o HUD de necessidades liga, o clique passa a controlar só o seu Sim, e a Lila começa a decidir ações sozinha (às vezes com *whim* espontâneo estilo Tomodachi).

Dados do creator: `data/catalog/appearance.json` + `data/traits/traits.json`. Slots no boneco (`SlotHair`, `SlotSkin`, `SlotTop`, …) e `art_params` existem para a arte trocar meshes/materiais depois, sem mudar a lógica.

## O que este protótipo cobre

Etapas do roadmap (`docs` de design do projeto):

| Etapa | Status |
|---|---|
| **E0 — Bootstrap** | Projeto, pastas, câmera órbita, cômodo placeholder |
| **E1 — Boneco andante** | Chibi em primitivas + movimento por clique + colisão com paredes |
| **E2 — Necessidades** | 5 barras, decaimento no tempo de jogo, objetos restauram |
| **E3 — Fila de ações** | Clique → enfileira → move → executa; cancelar do meio |
| **E4 — Creator v0** | Nome, cabelo, olhos, pele, roupa, traços → aparência no Sim modular |
| **E5 — Autônomo** | Utility AI no 2º personagem (Lila); whim espontâneo; fila > IA |

Ainda **não** estão no protótipo: social (E6), eventos (E7), carreira (E8), build mode (E9), save/load (E10).

## Estrutura do projeto

```text
res://
  project.godot
  data/                 # SÓ DADOS (JSON) — needs, interactions, traits, appearance, art/palette
  assets/shaders/       # toon flat + outline hull
  src/
    art/                # ArtPalette, TextureBaker, ArtMaterials
    core/               # EventBus, GameClock, DataRegistry (autoloads)
    sim/                # NeedSystem, ActionQueue, SimController
    cas/                # CharacterAppearance, TraitDef/TraitSet, CharacterProfile
    ai/                 # UtilityBrain, ActionCandidate
    world/              # cômodo, personagem (slots), câmera, clique, props
    ui/                 # NeedsHUD, CreatorUI (só observação / input de dados)
  scenes/boot/Main.tscn # cena jogável (creator → lote)
  tests/                # runner headless + suites
  tools/                # capture_screenshot, bake_art_textures
```

Fluxo: **Data → Systems → Scene nodes → UI**  
Regras de negócio não ficam na UI nem em `_draw`.

## Testes headless

**Por que não GUT neste estágio:** os sistemas críticos (`NeedSystem`, `ActionQueue`, `UtilityBrain`, `TraitSet`) são `RefCounted` puros, sem dependência de árvore de cena. Um runner `-s` evita addon externo. GUT pode entrar depois se a suíte crescer.

```bash
godot --headless --path . -s res://tests/run_tests.gd
```

Cobre: necessidades, fila, JSON (incl. traços/aparência), integração need+ação, creator/perfil/traços, Utility AI (score, idle-only, whim, decay por traço).

### O que só valida no editor (máquina local)

- Órbita/zoom/pan da câmera e “feel” do clique
- Preview visual do creator (troca de cabelo/olhos/cores) e leitura do 2º Sim
- Confirmar visualmente que o **rosto** aponta para a direção do movimento (convenção −Z)
- Timing real das decisões da IA, bob e duração das ações (barra de fome sobe ao terminar Comer)
- Highlight dos objetos e conforto da UI em tela cheia
- Sombras / MSAA

## Arte (direção híbrida)

Paleta, shaders e texturas pixeladas vivem fora da lógica de sim (`src/sim` não é tocado).

| Peça | Onde |
|---|---|
| **Paleta única** | `data/art/palette.json` — cores do mundo, móveis, personagem e parâmetros toon/outline |
| **Shaders** | `assets/shaders/toon_flat.gdshader` (2 bandas) e `assets/shaders/outline_hull.gdshader` (contorno fino estilo hand-drawn) |
| **Texturas geradas** | `src/art/texture_baker.gd` — piso, parede, madeira, tecido, metal e **rosto expressivo** (olhos grandes, blush, boca) em low-res + nearest |
| **Materiais** | `src/art/art_materials.gd` — aplica toon + outline; face usa atlas nearest sem hull no quad |
| **Ligação mínima** | `PrimitiveFactory`, `RoomBuilder`, `ChibiCharacter`, `scenes/boot/main.gd` (luz/ambiente) |

Estilo alvo (GDD): corpo/cenário chibi limpo com outline + rosto mais expressivo inspirado em textura PS1, sem jitter pesado.

```bash
# Exportar PNGs das texturas geradas (opcional)
godot --headless --path . -s res://tools/bake_art_textures.gd -- --out=/tmp/low-life-art
```

### O que validar no editor (arte)

- Leitura do contorno em ângulos extremos da órbita
- Proximidade do cartão facial (nearest) vs. aliasing
- Conforto da iluminação sol + fill em monitores diferentes

## Assets e licenças

Nenhum asset de terceiros. Personagem, cômodo e props são **primitivas geradas em código**; texturas e materiais de arte também são gerados/definidos no repo (`TextureBaker` / shaders / `palette.json`). Slots CAS (`SlotHair`, `SlotFace`, …) e `art_params` permitem a arte iterar sem mudar a lógica.

## Próximos passos (roadmap)

1. **E6** — Social + relação
2. **E7** — Eventos espontâneos
3. **E8** — Carreira stub
4. Seguir E9→E11 conforme o GDD do projeto

## Créditos

Design e roadmap: documento do projeto Life Sim.  
Engine: [Godot Engine](https://godotengine.org/) (MIT).
