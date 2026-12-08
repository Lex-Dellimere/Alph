// a minimal keep-alive server with std: a thread per connection answers every "\r\n\r\n" with the
// same 13-byte body. argv: port.
use std::io::{Read, Write};
use std::net::TcpListener;
use std::thread;

const ANSWER: &[u8] =
    b"HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 13\r\n\r\nHello, World!";

fn main() {
    let port: u16 = std::env::args().nth(1).unwrap().parse().unwrap();
    let l = TcpListener::bind(("0.0.0.0", port)).unwrap();
    for s in l.incoming() {
        let mut s = match s {
            Ok(s) => s,
            Err(_) => continue,
        };
        s.set_nodelay(true).ok();
        thread::spawn(move || {
            let mut buf = [0u8; 16384];
            let mut out = Vec::with_capacity(16384);
            let end = b"\r\n\r\n";
            let mut matched = 0;
            loop {
                let n = match s.read(&mut buf) {
                    Ok(0) | Err(_) => return,
                    Ok(n) => n,
                };
                out.clear();
                for &b in &buf[..n] {
                    matched = if b == end[matched] { matched + 1 } else if b == b'\r' { 1 } else { 0 };
                    if matched == 4 {
                        matched = 0;
                        out.extend_from_slice(ANSWER);
                    }
                }
                if !out.is_empty() && s.write_all(&out).is_err() {
                    return;
                }
            }
        });
    }
}
