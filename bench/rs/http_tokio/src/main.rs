// a keep-alive server on tokio. argv: port threads, then any word for one runtime for all.
use std::net::SocketAddr;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpSocket, TcpStream};
use tokio::runtime::Builder;

const ANSWER: &[u8] =
    b"HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 13\r\n\r\nHello, World!";

async fn serve(mut s: TcpStream) {
    s.set_nodelay(true).ok();
    let mut buf = [0u8; 4096];
    let end = b"\r\n\r\n";
    let mut m = 0;
    loop {
        let got = match s.read(&mut buf).await {
            Ok(0) | Err(_) => return,
            Ok(n) => n,
        };
        let mut asked = 0;
        for &b in &buf[..got] {
            m = if b == end[m] {
                m + 1
            } else if b == b'\r' {
                1
            } else {
                0
            };
            if m == 4 {
                m = 0;
                asked += 1;
            }
        }
        let sent = match asked {
            0 => continue,
            1 => s.write_all(ANSWER).await,
            _ => s.write_all(&ANSWER.repeat(asked)).await,
        };
        if sent.is_err() {
            return;
        }
    }
}

fn listener(at: SocketAddr, shared: bool) -> TcpListener {
    let s = TcpSocket::new_v4().unwrap();
    s.set_reuseaddr(true).unwrap();
    if shared {
        s.set_reuseport(true).unwrap();
    }
    s.bind(at).unwrap();
    s.listen(1024).unwrap()
}

async fn accept(at: SocketAddr, shared: bool) {
    let l = listener(at, shared);
    loop {
        if let Ok((s, _)) = l.accept().await {
            tokio::spawn(serve(s));
        }
    }
}

fn main() {
    let port: u16 = std::env::args().nth(1).unwrap().parse().unwrap();
    let threads: usize = std::env::args().nth(2).unwrap().parse().unwrap();
    let at = SocketAddr::from(([0, 0, 0, 0], port));
    if std::env::args().nth(3).is_some() {
        let rt = Builder::new_multi_thread()
            .worker_threads(threads)
            .enable_io()
            .build()
            .unwrap();
        rt.block_on(async move { tokio::spawn(accept(at, false)).await.unwrap() });
        return;
    }
    let mut each = Vec::new();
    for _ in 0..threads {
        each.push(std::thread::spawn(move || {
            let rt = Builder::new_current_thread().enable_io().build().unwrap();
            rt.block_on(accept(at, true));
        }));
    }
    for t in each {
        t.join().unwrap();
    }
}
