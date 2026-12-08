// R goroutines in a ring, each with an unbuffered channel, pass one token round T times.
package main

import (
	"fmt"
	"os"
	"syscall"
	"time"
)

const R = 10000
const T = 100

func cpuNs() int64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return u.Utime.Nano() + u.Stime.Nano()
}

func main() {
	chans := make([]chan int64, R)
	for i := range chans {
		chans[i] = make(chan int64)
	}
	done := make(chan int64)
	for i := 1; i < R; i++ {
		go func(in, out chan int64) {
			for h := range in {
				out <- h + 1
			}
		}(chans[i], chans[(i+1)%R])
	}
	go func() {
		laps := 0
		for h := range chans[0] {
			if h > 0 {
				laps++
				if laps == T {
					done <- h
					return
				}
			}
			chans[1] <- h + 1
		}
	}()
	cpu := cpuNs()
	start := time.Now()
	chans[0] <- 0
	hops := <-done
	wall := time.Since(start).Nanoseconds()
	cpu = cpuNs() - cpu
	if hops != R*T {
		fmt.Printf("FAIL %d hops\n", hops)
		os.Exit(1)
	}
	fmt.Printf("RESULT ring hops_per_s=%d ns_per_hop=%d cpu_pct=%d\n",
		hops*1000000000/wall, wall/hops, cpu*100/wall)
}
