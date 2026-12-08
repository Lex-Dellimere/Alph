// pieces of integer work on THREADS threads, each taking the next piece from a counter.
// argv: iterations per piece, pieces, threads, pieces per handoff.
use std::sync::atomic::{AtomicI64, AtomicU64, Ordering};
use std::sync::Arc;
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

fn piece(mut x: u64, iters: i64) -> u64 {
    for _ in 0..iters {
        x = x.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        x ^= x >> 29;
    }
    x
}

fn main() {
    let args: Vec<i64> = std::env::args().skip(1).map(|a| a.parse().unwrap()).collect();
    let (iters, chunks, threads) = (args[0], args[1], args[2]);
    let per = if args.len() > 3 { args[3] } else { 1 };
    let next = Arc::new(AtomicI64::new(0));
    let sum = Arc::new(AtomicU64::new(0));
    let cpu = cpu_ns();
    let at = Instant::now();
    let mut ts = Vec::new();
    for _ in 0..threads {
        let next = next.clone();
        let sum = sum.clone();
        ts.push(thread::spawn(move || {
            let mut mine = 0u64;
            loop {
                let c = next.fetch_add(per, Ordering::Relaxed);
                if c >= chunks {
                    break;
                }
                for i in c..(c + per).min(chunks) {
                    mine = mine.wrapping_add(piece(i as u64, iters));
                }
            }
            sum.fetch_add(mine, Ordering::Relaxed);
        }));
    }
    for t in ts {
        t.join().unwrap();
    }
    let wall = at.elapsed().as_nanos() as i64;
    let cpu = cpu_ns() - cpu;
    println!(
        "RESULT work pieces_per_s={} check={} cpu_pct={}",
        chunks * 1_000_000_000 / wall,
        sum.load(Ordering::Relaxed) % 1_000_000,
        cpu * 100 / wall
    );
}
