# alph

alph runs work where it will finish first: on this core, another core, a GPU, another machine or a board on a serial line. An actor is a state and a handler, a message is four words, and the same source builds for a microcontroller with no OS.

## Install

In your `mbuild.mettle`:

```mettle
fn deps() {
  mb_dep_path("alph", "../alph");
}
```

Then `import "alph/actor/actor";`. Build with `-s`, so that failed checks can be caught, and name a port with `-I`:

```bash
mettle --build -s --release main.mettle -I ../alph/ports/host -o main
```

## Example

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

## Reference

- [docs/start.md](docs/start.md): using the layers
- [docs/reference.md](docs/reference.md): every struct, constant and function of the layers
- [docs/guide.md](docs/guide.md) and [docs/api.md](docs/api.md): the first runtime
- [docs/hardware.md](docs/hardware.md): the first run on a Pico 2

## License

Apache License 2.0. See [LICENSE](LICENSE).
