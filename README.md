# openui-luanti

An OpenUI Lang renderer for [Luanti](https://www.luanti.org/), the free open-source voxel game. The model's answer is not a chat message or a page: it is a place built from blocks, streamed in while you watch, that you walk through and operate with your feet and hands.

![A pizza-party answer rendered as a block world](docs/pizza.png)

Ask a question in the game chat. The model writes one OpenUI Lang program, and each component rises on a plaza as its line arrives:

| OpenUI component | In the world | How you use it |
|---|---|---|
| `Plates` | a row of pressure plates | walk onto a plate to set the number |
| `Counter` | a minus block and a plus block | punch one |
| `Lever` | a switch | punch it |
| `Pick` | one pedestal per option | punch one |
| `Button` | a big block | punch it to send a follow-up to the model |
| `Towers` | a bar chart of block towers | |
| `Stat` | a monolith with one big number | |
| `Meter` | a bar of lamps | |
| `Table`, `List`, `Sign` | walls with text | |
| `Alert` | a coloured banner with a beacon | |
| `Section` | a walled district grouping other items | |

Inputs are bound to `$variables`, and outputs are expressions over them, so stepping on a plate rebuilds the towers and numbers immediately with no new model request.

![Walking onto a plate changes the trip length and the total](docs/tokyo.png)

## Run it

You need [Luanti 5.9+](https://www.luanti.org/downloads/) and Node 20+.

```sh
export THESYS_API_KEY=...   # an OpenUI Gateway key; leave unset to replay a bundled example
scripts/play.sh
```

The script links `game/` into Luanti's games folder (`~/.minetest/games`, or set `LUANTI_USER_PATH`), starts the bridge and opens the world. The mod needs HTTP access, which `luanti.conf` grants with `secure.http_mods = openui`.

In the game:

- Press `T` and type a question, for example `budget for a week in Tokyo`.
- Start a message with `+` to change the current world instead of replacing it, for example `+ add flights`.
- `/source` shows the OpenUI Lang as it streams.
- `/cam x y z yaw pitch seconds` glides the camera, for recording.
- Press `K` to fly.

## How it works

```
Luanti mod (Lua)  <-- GET /tree, POST /set, POST /ask -->  bridge (Node)  <-->  OpenUI Gateway
```

- **`bridge/`** defines the component library with `@openuidev/lang-core`, generates the system prompt from it, and feeds the model's stream into the OpenUI streaming parser. It keeps the reactive store, evaluates the program, and serves the current tree as JSON. `/set` writes a variable and the tree is re-evaluated; `+` requests use OpenUI edit mode and merge the returned statements into the program.
- **`game/mods/openui/`** polls the tree, lays components out on terraces, and diffs the wanted blocks against the world so only changed blocks are placed, a few per tick. Text is drawn from a bitmap font composed into textures (`scripts/font.py` generates the glyphs).

Settings: `OPENUI_MODEL` (default `google/gemini-3.6-flash-free`), `OPENUI_BASE_URL`, `PORT`, and the Luanti setting `openui_bridge`.

## Test

```sh
cd bridge && npm test
```

## Limits

- Tested on Linux only.
- Expressions have no power operator, so compound-interest answers are approximations.
- Text is ASCII; other characters show as `?`.
