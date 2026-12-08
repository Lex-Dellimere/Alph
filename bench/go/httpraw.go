// a minimal keep-alive server: a goroutine per connection answers every "\r\n\r\n" with the same
// 13-byte body. argv: port.
package main

import (
	"net"
	"os"
)

const answer = "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 13\r\n\r\nHello, World!"

func serve(c net.Conn) {
	buf := make([]byte, 16384)
	out := make([]byte, 0, 16384)
	matched := 0
	end := "\r\n\r\n"
	for {
		n, err := c.Read(buf)
		if err != nil {
			c.Close()
			return
		}
		out = out[:0]
		for _, b := range buf[:n] {
			if b == end[matched] {
				matched++
			} else if b == '\r' {
				matched = 1
			} else {
				matched = 0
			}
			if matched == 4 {
				matched = 0
				out = append(out, answer...)
			}
		}
		if len(out) > 0 {
			if _, err := c.Write(out); err != nil {
				c.Close()
				return
			}
		}
	}
}

func main() {
	l, err := net.Listen("tcp", ":"+os.Args[1])
	if err != nil {
		os.Exit(1)
	}
	for {
		c, err := l.Accept()
		if err != nil {
			continue
		}
		go serve(c)
	}
}
