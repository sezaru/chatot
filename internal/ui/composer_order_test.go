package ui

import (
	"context"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/diamondburned/gotk4/pkg/gtk/v4"

	"chatot/internal/client"
)

// slowUploads is a backend whose uploads finish in the reverse of the
// order they started, the way a big first picture's does.
type slowUploads struct {
	*client.Fake
	mu   sync.Mutex
	sent []string
	all  sync.WaitGroup
}

func (s *slowUploads) SendMedia(ctx context.Context, jid string, a client.Attachment, replyTo *client.MsgRef) (string, error) {
	defer s.all.Done()
	n := strings.TrimSuffix(filepath.Base(a.LocalPath), ".jpg")
	time.Sleep(time.Duration('9'-n[0]) * 10 * time.Millisecond)
	s.mu.Lock()
	s.sent = append(s.sent, n)
	s.mu.Unlock()
	return "id-" + n, nil
}

func TestTrayBatchGoesOutInPickOrder(t *testing.T) {
	if !gtk.InitCheck() {
		t.Skip("no display")
	}
	b := &slowUploads{Fake: client.NewFake()}
	c := NewComposer(b)
	c.SetChat("a@s.whatsapp.net")
	items := []trayItem{{Path: "/p/1.jpg"}, {Path: "/p/2.jpg"}, {Path: "/p/3.jpg"}, {Path: "/p/4.jpg"}}
	b.all.Add(len(items))
	c.SendTrayItems(items)
	b.all.Wait()
	if got := strings.Join(b.sent, ","); got != "1,2,3,4" {
		t.Errorf("pictures went out as %s, want 1,2,3,4", got)
	}
}
