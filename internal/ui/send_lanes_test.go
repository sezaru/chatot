package ui

import (
	"sync"
	"testing"
	"time"
)

func TestSendLanesKeepQueueOrderWithinAChat(t *testing.T) {
	var l sendLanes
	var mu sync.Mutex
	var got []int
	var wg sync.WaitGroup
	// The first send is the slowest, as a big picture's upload is: the
	// others must still wait for it.
	for i := 0; i < 5; i++ {
		wg.Add(1)
		l.Go("chat", func() {
			defer wg.Done()
			time.Sleep(time.Duration(5-i) * 5 * time.Millisecond)
			mu.Lock()
			got = append(got, i)
			mu.Unlock()
		})
	}
	wg.Wait()
	for i, v := range got {
		if v != i {
			t.Fatalf("sends ran in order %v, want 0..4", got)
		}
	}
}

func TestSendLanesDoNotHoldOtherChats(t *testing.T) {
	var l sendLanes
	release := make(chan struct{})
	l.Go("slow", func() { <-release })
	ran := make(chan struct{})
	l.Go("other", func() { close(ran) })
	select {
	case <-ran:
	case <-time.After(2 * time.Second):
		t.Fatal("a send to another chat waited on a stuck one")
	}
	close(release)
}

func TestSendLanesForgetAnIdleChat(t *testing.T) {
	var l sendLanes
	done := make(chan struct{})
	l.Go("chat", func() { close(done) })
	<-done
	deadline := time.Now().Add(2 * time.Second)
	for {
		l.mu.Lock()
		n := len(l.tails)
		l.mu.Unlock()
		if n == 0 {
			return
		}
		if time.Now().After(deadline) {
			t.Fatalf("%d lanes left after every send finished", n)
		}
		time.Sleep(time.Millisecond)
	}
}
