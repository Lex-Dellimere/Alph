// P producer goroutines each send M values to one consumer over a channel holding 1024.
package main

import (
	"fmt"
	"os"
	"syscall"
	"time"
)

const P = 7
const M = 200000

func cpuNs() int64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return u.Utime.Nano() + u.Stime.Nano()
}

func main() {
	ch := make(chan int, 1024)
	cpu := cpuNs()
	start := time.Now()
	for i := 0; i < P; i++ {
		go func(i int) {
			for n := 0; n < M; n++ {
				ch <- i
			}
		}(i)
	}
	var count [P]int
	for n := 0; n < P*M; n++ {
		count[<-ch]++
	}
	wall := time.Since(start).Nanoseconds()
	cpu = cpuNs() - cpu
	for i := 0; i < P; i++ {
		if count[i] != M {
			fmt.Printf("FAIL producer %d delivered %d\n", i, count[i])
			os.Exit(1)
		}
	}
	fmt.Printf("RESULT fanin msgs_per_s=%d cpu_pct=%d\n", int64(P*M)*1000000000/wall, cpu*100/wall)
}
