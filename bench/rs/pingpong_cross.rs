// two threads send a word back and forth over std mpsc channels K times, each round trip timed.
use std::sync::mpsc;
use std::thread;
use std::time::Instant;

extern "C" {
    fn getrusage(who: i32, usage: *mut [i64; 18]) -> i32;
}

fn cpu_ns() -> i64 {
    let mut u = [0i64; 18];
    unsafe { getrusage(0, &mut u) };
    (u[0] + u[2]) * 1_000_000_000 + (u[1] + u[3]) * 1000
}

const K: usize = 200000;
const WARM: usize = 1000;

fn main() {
    let (ping_tx, ping_rx) = mpsc::channel::<u64>();
    let (pong_tx, pong_rx) = mpsc::channel::<u64>();
    let ponger = thread::spawn(move || {
        for n in ping_rx {
            pong_tx.send(n + 1).unwrap();
        }
    });
    let mut rtt = vec![0i64; K];
    let mut wall = Instant::now();
    let mut cpu = 0;
    for n in 0..(WARM + K) as u64 {
        if n as usize == WARM {
            wall = Instant::now();
            cpu = cpu_ns();
        }
        let at = Instant::now();
        ping_tx.send(n).unwrap();
        let got = pong_rx.recv().unwrap();
        let took = at.elapsed().as_nanos() as i64;
        if got != n + 1 {
            println!("FAIL wrong answer");
            std::process::exit(1);
        }
        if n as usize >= WARM {
            rtt[n as usize - WARM] = took;
        }
    }
    let wall = wall.elapsed().as_nanos() as i64;
    let cpu = cpu_ns() - cpu;
    drop(ping_tx);
    ponger.join().unwrap();
    let total: i64 = rtt.iter().sum();
    rtt.sort_unstable();
    println!(
        "RESULT pingpong_cross rtt_p50_ns={} rtt_p99_ns={} round_trips_per_s={} cpu_pct={}",
        rtt[K / 2],
        rtt[K * 99 / 100],
        K as i64 * 1_000_000_000 / total,
        cpu * 100 / wall
    );
}
