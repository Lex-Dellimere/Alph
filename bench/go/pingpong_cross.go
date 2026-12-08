// two goroutines send a word back and forth over unbuffered channels K times, each round trip
// timed. LOCK=1 locks each to its own OS thread, so the two run on two cores; without it the
// runtime places them, and usually runs both on one thread.
package main

import (
	"fmt"
	"os"
	"runtime"
	"sort"
	"syscall"
	"time"
)

const K = 200000
const WARM = 1000

func cpuNs() int64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return u.Utime.Nano() + u.Stime.Nano()
}

func main() {
	lock := os.Getenv("LOCK") == "1"
	ping := make(chan int64)
	pong := make(chan int64)
	done := make(chan []int64)
	var wall time.Duration
	var cpu int64
	go func() {
		if lock {
			runtime.LockOSThread()
		}
		for n := range ping {
			pong <- n + 1
		}
	}()
	go func() {
		if lock {
			runtime.LockOSThread()
		}
		rtt := make([]int64, K)
		start := time.Now()
		for n := int64(0); n < WARM+K; n++ {
			if n == WARM {
				wall = time.Since(start)
				cpu = cpuNs()
			}
			at := time.Since(start)
			ping <- n
			if got := <-pong; got != n+1 {
				fmt.Println("FAIL wrong answer")
				os.Exit(1)
			}
			if n >= WARM {
				rtt[n-WARM] = int64(time.Since(start) - at)
			}
		}
		wall = time.Since(start) - wall
		cpu = cpuNs() - cpu
		close(ping)
		done <- rtt
	}()
	rtt := <-done
	var total int64
	for _, v := range rtt {
		total += v
	}
	sort.Slice(rtt, func(i, j int) bool { return rtt[i] < rtt[j] })
	name := "pingpong_cross"
	if !lock {
		name = "pingpong_placed"
	}
	fmt.Printf("RESULT %s rtt_p50_ns=%d rtt_p99_ns=%d round_trips_per_s=%d cpu_pct=%d\n",
		name, rtt[K/2], rtt[K*99/100], int64(K)*1000000000/total, cpu*100/int64(wall))
}
