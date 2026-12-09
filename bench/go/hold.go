// N goroutines wait at once, each on a channel of its own, and the program says how many bytes of
// memory each takes.
package main

import (
	"fmt"
	"sync"
	"syscall"
)

const N = 100000

func peakKB() int64 {
	var u syscall.Rusage
	syscall.Getrusage(syscall.RUSAGE_SELF, &u)
	return u.Maxrss
}

func main() {
	before := peakKB()
	chans := make([]chan int, N)
	var started sync.WaitGroup
	for i := range chans {
		chans[i] = make(chan int)
		started.Add(1)
		go func(c chan int) {
			started.Done()
			<-c
		}(chans[i])
	}
	started.Wait()
	after := peakKB()
	fmt.Printf("RESULT hold actors=%d bytes_per_actor=%d\n", N, (after-before)*1024/N)
}
