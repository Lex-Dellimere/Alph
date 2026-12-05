# alph

alph is an actor runtime for [Mettle](https://github.com/The-Mettle-Project/Mettle). it runs each job where it will finish first: on this core, another core, a GPU, another machine or a board on a serial line, and the same source builds for a microcontroller with no OS.

## install

add it to `mbuild.mettle`:

```mettle
fn deps() {
  mb_dep("alph", "v0.5.1");
}
```

then `import "alph/actor/actor";`. build with `-s` so alph can catch a failed check, and name a port with `-I` (`ports/host` for x86-64 linux):

```bash
mettle --build -s --release main.mettle -I ../alph/ports/host -o main
```

## example

```mettle
import "std/io";
import "alph/actor/actor";

const ADD: Word = 1;

struct Counter {
  total: Word;
}

fn counter(a: AlphActor*, m: AlphMsg*) -> Word {
  var c: Counter* = (Counter*)a->state;
  c->total = c->total + m->arg;
  if (c->total >= 6) {
    println("total {c->total}");
    a->node->stop();
  }
  return 0;
}

var g_node: AlphNode;
var g_actors: AlphActor[4];
var g_mail: AlphMsg[32];

fn main() -> int32 {
  var c: Counter;
  c.total = 0;
  g_node.init(&g_actors[0], 4, &g_mail[0], 8);
  var pid: Word = g_node.spawn(&counter, (rawptr)&c);
  for i in 1..4 {
    g_node.send(pid, ADD, (Word)i);
  }
  g_node.run();
  return 0;
}
```

## docs

- [docs/start.md](docs/start.md): guide to the layers
- [docs/reference.md](docs/reference.md): API reference for the layers
- [docs/guide.md](docs/guide.md): guide to the `alph_node_` runtime
- [docs/api.md](docs/api.md): API reference for the `alph_node_` runtime
- [docs/hardware.md](docs/hardware.md): bringing alph up on a Pico 2

## license

Apache-2.0. see [LICENSE](LICENSE).
