// P producer threads each send M values to one consumer over a std sync_channel holding 1024.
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

const P: usize = 7;
const M: usize = 200000;

fn main() {
    let (tx, rx) = mpsc::sync_channel::<usize>(1024);
    let cpu = cpu_ns();
    let start = Instant::now();
    let mut producers = Vec::new();
    for i in 0..P {
        let tx = tx.clone();
        producers.push(thread::spawn(move || {
            for _ in 0..M {
                tx.send(i).unwrap();
            }
        }));
    }
    let mut count = [0usize; P];
    for _ in 0..P * M {
        count[rx.recv().unwrap()] += 1;
    }
    let wall = start.elapsed().as_nanos() as i64;
    let cpu = cpu_ns() - cpu;
    for p in producers {
        p.join().unwrap();
    }
    if count.iter().any(|&c| c != M) {
        println!("FAIL counts {:?}", count);
        std::process::exit(1);
    }
    println!(
        "RESULT fanin msgs_per_s={} cpu_pct={}",
        (P * M) as i64 * 1_000_000_000 / wall,
        cpu * 100 / wall
    );
}
