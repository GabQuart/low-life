# Low Life

Jogo **life sim 3D low poly** para PC (nome provisório), feito em **Godot 4**.

Inspiração de gameplay: Tomodachi Life + The Sims 4. Direção visual do protótipo: híbrido chibi limpo + face expressiva (placeholders em primitivas por enquanto).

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
godot --path . --quit-after 2      # sobe a cena e sai (smoke)
godot --headless --path . -s res://tests/run_tests.gd
```

## Controles (protótipo)

| Controle | Ação |
|---|---|
| **Clique esquerdo** no chão | Personagem anda até o ponto |
| **Clique esquerdo** em um objeto | Enfileira a ação principal (comer, dormir, etc.) |
| **Botão direito** + arrastar | Órbita da câmera |
| **Botão do meio** + arrastar | Pan da câmera |
| **Scroll** | Zoom |
| **X** | Cancela a ação do **meio** da fila (se houver ≥ 3) |

Objetos no cômodo: geladeira, cama, sofá, TV, pia.

## O que este protótipo cobre

Etapas do roadmap (`docs` de design do projeto):

| Etapa | Status |
|---|---|
| **E0 — Bootstrap** | Projeto, pastas, câmera órbita, cômodo placeholder |
| **E1 — Boneco andante** | Chibi em primitivas + movimento por clique + colisão com paredes |
| **E2 — Necessidades** | 5 barras, decaimento no tempo de jogo, objetos restauram |
| **E3 — Fila de ações** | Clique → enfileira → move → executa; cancelar do meio |

Ainda **não** estão no protótipo: creator (E4), IA autônoma (E5), social (E6), eventos (E7), carreira (E8), build mode (E9), save/load (E10).

## Estrutura do projeto

```text
res://
  project.godot
  data/                 # SÓ DADOS (JSON) — needs, interactions, …
  src/
    core/               # EventBus, GameClock, DataRegistry (autoloads)
    sim/                # NeedDef, NeedSystem, ActionQueue, SimController
    world/              # cômodo, personagem, câmera, clique, props
    ui/                 # NeedsHUD (só observação)
  scenes/boot/Main.tscn # cena jogável
  tests/                # runner headless + suites
```

Fluxo: **Data → Systems → Scene nodes → UI**  
Regras de negócio não ficam na UI nem em `_draw`.

## Testes headless

**Por que não GUT neste estágio:** os sistemas críticos (`NeedSystem`, `ActionQueue`) são `RefCounted` puros, sem dependência de árvore de cena. Um runner `-s` evita addon externo, UID de plugin e manutenção extra no bootstrap. GUT pode entrar depois se a suíte crescer (cenas, inputs, regressão visual).

```bash
godot --headless --path . -s res://tests/run_tests.gd
```

Cobre: decaimento/restauração de necessidades, clamp, carga dos JSON, fila (enqueue / begin / cancel middle / complete).

### O que só valida no editor (máquina local)

- Órbita/zoom/pan da câmera e “feel” do clique
- Highlight dos objetos e leitura visual do cômodo/chibi
- Timing real das animações de bob e duração das ações
- Sombras, MSAA e conforto da UI em tela cheia

## Assets e licenças

Nenhum asset de terceiros. Personagem, cômodo e props são **primitivas geradas em código** (`PrimitiveFactory` / `RoomBuilder` / `ChibiCharacter`).

## Próximos passos (roadmap)

1. **E4** — Creator v0 (cabelo/olho/cor)
2. **E5** — Utility AI no 2º personagem
3. **E6** — Social + relação
4. Seguir E7→E11 conforme o GDD do projeto

## Créditos

Design e roadmap: documento do projeto Life Sim.  
Engine: [Godot Engine](https://godotengine.org/) (MIT).
