// pieces of integer work on GOMAXPROCS goroutines, each taking the next piece from a counter.
// argv: iterations per piece, pieces, pieces per handoff.
package main

import (
	"fmt"
	"os"
	"runtime"
	"strconv"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

func cpuNs() int64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return u.Utime.Nano() + u.Stime.Nano()
}

func piece(x uint64, iters int64) uint64 {
	for i := int64(0); i < iters; i++ {
		x = x*6364136223846793005 + 1442695040888963407
		x ^= x >> 29
	}
	return x
}

func main() {
	iters, _ := strconv.ParseInt(os.Args[1], 10, 64)
	chunks, _ := strconv.ParseInt(os.Args[2], 10, 64)
	per := int64(1)
	if len(os.Args) > 3 {
		per, _ = strconv.ParseInt(os.Args[3], 10, 64)
	}
	var next int64 = -per
	var sum uint64
	var wg sync.WaitGroup
	cpu := cpuNs()
	at := time.Now()
	for w := 0; w < runtime.GOMAXPROCS(0); w++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			var mine uint64
			for {
				c := atomic.AddInt64(&next, per)
				if c >= chunks {
					break
				}
				for i := c; i < c+per && i < chunks; i++ {
					mine += piece(uint64(i), iters)
				}
			}
			atomic.AddUint64(&sum, mine)
		}()
	}
	wg.Wait()
	wall := time.Since(at).Nanoseconds()
	cpu = cpuNs() - cpu
	fmt.Printf("RESULT work pieces_per_s=%d check=%d cpu_pct=%d\n",
		chunks*1000000000/wall, sum%1000000, cpu*100/wall)
}
