package ui

import "sync"

// sendLanes runs a chat's sends one after another, in the order they were
// queued. Each send uploads before it goes out, so sends started side by
// side reach the chat in the order their uploads finish: a batch of
// pictures arrived shuffled. Chats do not wait on each other.
type sendLanes struct {
	mu    sync.Mutex
	tails map[string]chan struct{}
}

// Go queues f behind every send already queued for chat and returns at
// once; f runs on its own goroutine. The order of Go calls is the order the
// sends run in, so call it from one goroutine (the GTK main loop).
func (l *sendLanes) Go(chat string, f func()) {
	done := make(chan struct{})
	l.mu.Lock()
	if l.tails == nil {
		l.tails = map[string]chan struct{}{}
	}
	prev := l.tails[chat]
	l.tails[chat] = done
	l.mu.Unlock()

	go func() {
		defer func() {
			l.mu.Lock()
			if l.tails[chat] == done {
				delete(l.tails, chat)
			}
			l.mu.Unlock()
			close(done)
		}()
		if prev != nil {
			<-prev
		}
		f()
	}()
}
