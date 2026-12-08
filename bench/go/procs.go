// starts N runs of /usr/bin/true with os/exec, JOBS goroutines at a time.
package main

import (
	"fmt"
	"os"
	"os/exec"
	"sync"
	"sync/atomic"
)

const N = 2000
const JOBS = 16

func main() {
	var next, bad int64
	var wg sync.WaitGroup
	for j := 0; j < JOBS; j++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for atomic.AddInt64(&next, 1) <= N {
				if exec.Command("/usr/bin/true").Run() != nil {
					atomic.AddInt64(&bad, 1)
				}
			}
		}()
	}
	wg.Wait()
	if bad != 0 {
		fmt.Println("FAIL", bad, "bad")
		os.Exit(1)
	}
}
