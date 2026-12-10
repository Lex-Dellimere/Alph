// N goroutines wait at once, each on a channel of its own, and the program says how many bytes of
// memory each takes.
package main

import (
	"fmt"
	"os"
	"strings"
	"sync"
)

const N = 100000

// the resident set this process holds, in KB, from its page tables. getrusage's peak starts at
// the peak of the program that ran exec, so the growth of that peak leaves out part of a run.
func heldKB() int64 {
	text, err := os.ReadFile("/proc/self/smaps_rollup")
	if err != nil {
		return 0
	}
	var kb int64
	at := strings.Index(string(text), "Rss:")
	if at < 0 {
		return 0
	}
	fmt.Sscanf(string(text[at:]), "Rss: %d", &kb)
	return kb
}

func main() {
	before := heldKB()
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
	after := heldKB()
	fmt.Printf("RESULT hold actors=%d bytes_per_actor=%d\n", N, (after-before)*1024/N)
}
