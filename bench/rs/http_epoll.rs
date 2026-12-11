// a keep-alive server on epoll with std alone: each thread has a listener and an epoll of its own.
use std::ffi::c_void;
use std::thread;

const ANSWER: &[u8] =
    b"HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 13\r\n\r\nHello, World!";

const AF_INET: i32 = 2;
const SOCK_STREAM: i32 = 1;
const SOCK_NONBLOCK: i32 = 0o4000;
const SOL_SOCKET: i32 = 1;
const SO_REUSEADDR: i32 = 2;
const SO_REUSEPORT: i32 = 15;
const IPPROTO_TCP: i32 = 6;
const TCP_NODELAY: i32 = 1;
const EPOLLIN: u32 = 1;
const EPOLL_CTL_ADD: i32 = 1;
const LISTENER: u64 = 1;

#[repr(C)]
struct SockAddrIn {
    family: u16,
    port: u16,
    addr: u32,
    zero: [u8; 8],
}

// the kernel packs this record on x86-64 only
#[cfg_attr(target_arch = "x86_64", repr(C, packed))]
#[cfg_attr(not(target_arch = "x86_64"), repr(C))]
#[derive(Clone, Copy)]
struct Event {
    events: u32,
    data: u64,
}

extern "C" {
    fn socket(domain: i32, kind: i32, protocol: i32) -> i32;
    fn setsockopt(fd: i32, level: i32, name: i32, value: *const i32, len: u32) -> i32;
    fn bind(fd: i32, at: *const SockAddrIn, len: u32) -> i32;
    fn listen(fd: i32, backlog: i32) -> i32;
    fn accept4(fd: i32, at: *mut u8, len: *mut u32, flags: i32) -> i32;
    fn epoll_create1(flags: i32) -> i32;
    fn epoll_ctl(ep: i32, op: i32, fd: i32, event: *mut Event) -> i32;
    fn epoll_wait(ep: i32, events: *mut Event, max: i32, timeout: i32) -> i32;
    fn read(fd: i32, buf: *mut c_void, count: usize) -> isize;
    fn write(fd: i32, buf: *const c_void, count: usize) -> isize;
    fn close(fd: i32) -> i32;
}

fn watch(ep: i32, fd: i32, mark: u64) {
    let mut e = Event {
        events: EPOLLIN,
        data: (fd as u64) << 32 | mark,
    };
    unsafe {
        epoll_ctl(ep, EPOLL_CTL_ADD, fd, &mut e);
    }
}

fn listener(port: u16) -> i32 {
    let one: i32 = 1;
    let at = SockAddrIn {
        family: AF_INET as u16,
        port: port.to_be(),
        addr: 0,
        zero: [0; 8],
    };
    unsafe {
        let l = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0);
        setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &one, 4);
        setsockopt(l, SOL_SOCKET, SO_REUSEPORT, &one, 4);
        bind(l, &at, 16);
        listen(l, 1024);
        l
    }
}

fn accept_all(ep: i32, l: i32, matched: &mut [u8]) {
    let one: i32 = 1;
    loop {
        let c = unsafe { accept4(l, std::ptr::null_mut(), std::ptr::null_mut(), SOCK_NONBLOCK) };
        if c < 0 {
            return;
        }
        unsafe {
            setsockopt(c, IPPROTO_TCP, TCP_NODELAY, &one, 4);
        }
        matched[c as usize] = 0;
        watch(ep, c, 0);
    }
}

fn serve(port: u16) {
    let l = listener(port);
    let ep = unsafe { epoll_create1(0) };
    watch(ep, l, LISTENER);
    let mut matched = vec![0u8; 65536];
    let mut events = [Event { events: 0, data: 0 }; 256];
    let mut buf = [0u8; 16384];
    let mut out: Vec<u8> = Vec::with_capacity(16384);
    let end = b"\r\n\r\n";
    loop {
        let n = unsafe { epoll_wait(ep, events.as_mut_ptr(), 256, -1) };
        for k in 0..n.max(0) as usize {
            let data = events[k].data;
            let fd = (data >> 32) as i32;
            if data & LISTENER != 0 {
                accept_all(ep, l, &mut matched);
                continue;
            }
            let got = unsafe { read(fd, buf.as_mut_ptr() as *mut c_void, buf.len()) };
            if got <= 0 {
                unsafe {
                    close(fd);
                }
                continue;
            }
            let mut m = matched[fd as usize] as usize;
            out.clear();
            for &b in &buf[..got as usize] {
                m = if b == end[m] {
                    m + 1
                } else if b == b'\r' {
                    1
                } else {
                    0
                };
                if m == 4 {
                    m = 0;
                    out.extend_from_slice(ANSWER);
                }
            }
            matched[fd as usize] = m as u8;
            if out.is_empty() {
                continue;
            }
            let put = unsafe { write(fd, out.as_ptr() as *const c_void, out.len()) };
            if put != out.len() as isize {
                unsafe {
                    close(fd);
                }
            }
        }
    }
}

fn main() {
    let port: u16 = std::env::args().nth(1).unwrap().parse().unwrap();
    let threads: usize = std::env::args().nth(2).unwrap().parse().unwrap();
    for _ in 1..threads {
        thread::spawn(move || serve(port));
    }
    serve(port);
}
