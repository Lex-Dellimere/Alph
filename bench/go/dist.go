// two processes over loopback TCP, TLS 1.3 when TLS=1. the client times K round trips of a word
// to an echo goroutine, then streams N words to a sink on a second connection that acks every
// ACK of them, with at most AHEAD acks owed. argv: s or c.
package main

import (
	"bufio"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"encoding/binary"
	"fmt"
	"io"
	"math/big"
	"net"
	"os"
	"sort"
	"syscall"
	"time"
)

const K = 50000
const WARM = 1000
const N = 500000
const ACK = 1000
const AHEAD = 10
const ADDR = "127.0.0.1:17511"

func cpuNs() int64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return u.Utime.Nano() + u.Stime.Nano()
}

func cert() tls.Certificate {
	key, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	tmpl := x509.Certificate{SerialNumber: big.NewInt(1), NotAfter: time.Now().Add(time.Hour)}
	der, _ := x509.CreateCertificate(rand.Reader, &tmpl, &tmpl, &key.PublicKey, key)
	return tls.Certificate{Certificate: [][]byte{der}, PrivateKey: key}
}

func serve(c net.Conn) {
	r := bufio.NewReader(c)
	w := bufio.NewWriter(c)
	var b [9]byte
	sunk := uint64(0)
	for {
		if _, err := io.ReadFull(r, b[:]); err != nil {
			return
		}
		if b[0] == 'p' {
			binary.LittleEndian.PutUint64(b[1:], binary.LittleEndian.Uint64(b[1:])+1)
			w.Write(b[:])
			w.Flush()
			continue
		}
		sunk++
		if sunk%ACK == 0 {
			binary.LittleEndian.PutUint64(b[1:], sunk)
			w.Write(b[:])
			w.Flush()
		}
	}
}

func main() {
	secure := os.Getenv("TLS") == "1"
	if os.Args[1] == "s" {
		var l net.Listener
		var err error
		if secure {
			conf := &tls.Config{Certificates: []tls.Certificate{cert()}, MinVersion: tls.VersionTLS13}
			l, err = tls.Listen("tcp", ADDR, conf)
		} else {
			l, err = net.Listen("tcp", ADDR)
		}
		if err != nil {
			fmt.Println("FAIL", err)
			os.Exit(1)
		}
		for {
			c, err := l.Accept()
			if err != nil {
				return
			}
			go serve(c)
		}
	}
	dial := func() net.Conn {
		for i := 0; i < 100; i++ {
			var c net.Conn
			var err error
			if secure {
				c, err = tls.Dial("tcp", ADDR, &tls.Config{InsecureSkipVerify: true})
			} else {
				c, err = net.Dial("tcp", ADDR)
			}
			if err == nil {
				return c
			}
			time.Sleep(20 * time.Millisecond)
		}
		fmt.Println("FAIL no server")
		os.Exit(1)
		return nil
	}
	c := dial()
	r := bufio.NewReader(c)
	var b [9]byte
	rtt := make([]int64, K)
	start := time.Now()
	for n := uint64(0); n < WARM+K; n++ {
		at := time.Since(start)
		b[0] = 'p'
		binary.LittleEndian.PutUint64(b[1:], n)
		c.Write(b[:])
		if _, err := io.ReadFull(r, b[:]); err != nil || binary.LittleEndian.Uint64(b[1:]) != n+1 {
			fmt.Println("FAIL wrong answer")
			os.Exit(1)
		}
		if n >= WARM {
			rtt[n-WARM] = int64(time.Since(start) - at)
		}
	}
	var total int64
	for _, v := range rtt {
		total += v
	}
	sort.Slice(rtt, func(i, j int) bool { return rtt[i] < rtt[j] })
	s := dial()
	sr := bufio.NewReader(s)
	sw := bufio.NewWriter(s)
	acked := make(chan uint64, 2*AHEAD)
	go func() {
		var a [9]byte
		for {
			if _, err := io.ReadFull(sr, a[:]); err != nil {
				return
			}
			acked <- binary.LittleEndian.Uint64(a[1:])
		}
	}()
	cpu := cpuNs()
	at := time.Now()
	sent, got := uint64(0), uint64(0)
	for got < N {
		for sent < N && sent-got < AHEAD*ACK {
			b[0] = 'w'
			binary.LittleEndian.PutUint64(b[1:], sent)
			sw.Write(b[:])
			sent++
		}
		sw.Flush()
		got = <-acked
	}
	wall := time.Since(at).Nanoseconds()
	cpu = cpuNs() - cpu
	fmt.Printf("RESULT dist rtt_p50_ns=%d rtt_p99_ns=%d round_trips_per_s=%d msgs_per_s=%d "+
		"cpu_pct=%d\n", rtt[K/2], rtt[K*99/100], int64(K)*1000000000/total,
		int64(N)*1000000000/wall, cpu*100/wall)
}
