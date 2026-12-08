// a parent starts N goroutines, at most WINDOW alive at once. each sends the parent one value and
// ends.
package main

import (
	"fmt"
	"syscall"
	"time"
)

const N = 200000
const WINDOW = 256

func cpuNs() int64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return u.Utime.Nano() + u.Stime.Nano()
}

func main() {
	hello := make(chan int, WINDOW)
	cpu := cpuNs()
	start := time.Now()
	spawned, back := 0, 0
	for back < N {
		for spawned < N && spawned-back < WINDOW {
			go func() { hello <- 1 }()
			spawned++
		}
		back += <-hello
	}
	wall := time.Since(start).Nanoseconds()
	cpu = cpuNs() - cpu
	fmt.Printf("RESULT spawn spawns_per_s=%d ns_per_spawn=%d cpu_pct=%d\n",
		int64(N)*1000000000/wall, wall/N, cpu*100/wall)
}
