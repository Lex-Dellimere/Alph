// starts N runs of /usr/bin/true with std::process, JOBS threads at a time.
use std::process::Command;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use std::thread;

const N: usize = 2000;
const JOBS: usize = 16;

fn main() {
    let next = Arc::new(AtomicUsize::new(0));
    let bad = Arc::new(AtomicUsize::new(0));
    let mut threads = Vec::new();
    for _ in 0..JOBS {
        let next = next.clone();
        let bad = bad.clone();
        threads.push(thread::spawn(move || {
            while next.fetch_add(1, Ordering::Relaxed) < N {
                match Command::new("/usr/bin/true").status() {
                    Ok(s) if s.success() => {}
                    _ => {
                        bad.fetch_add(1, Ordering::Relaxed);
                    }
                }
            }
        }));
    }
    for t in threads {
        t.join().unwrap();
    }
    if bad.load(Ordering::Relaxed) != 0 {
        println!("FAIL bad");
        std::process::exit(1);
    }
}
