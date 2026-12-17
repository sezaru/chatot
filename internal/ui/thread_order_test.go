package ui

import (
	"strings"
	"testing"

	"github.com/diamondburned/gotk4/pkg/gtk/v4"

	"chatot/internal/client"
)

func TestThreadInsertAt(t *testing.T) {
	msgs := []client.Message{{TS: 10}, {TS: 20}, {TS: 20}, {TS: 30}}
	cases := []struct {
		ts   int64
		want int
	}{
		{40, 4}, // newest: the foot
		{30, 4}, // same second as the last: after it
		{25, 3},
		{20, 3}, // after both rows of its second
		{15, 1},
		{5, 0},
		{0, 4}, // no time: the foot, as before
	}
	for _, c := range cases {
		if got := threadInsertAt(msgs, len(msgs), c.ts); got != c.want {
			t.Errorf("ts %d: at %d, want %d", c.ts, got, c.want)
		}
	}
	// Rows past n (the typing sentinel) are never passed.
	withTyping := append(msgs[:len(msgs):len(msgs)], client.Message{ID: typingSentinelID})
	if got := threadInsertAt(withTyping, len(msgs), 40); got != len(msgs) {
		t.Errorf("newest with typing row: at %d, want %d", got, len(msgs))
	}
}

// storedPage is a backend whose chat holds a fixed page of messages.
type storedPage struct {
	*client.Fake
	jid  string
	page []client.Message
}

func (s *storedPage) Messages(jid string, limit int) ([]client.Message, error) {
	if jid != s.jid {
		return s.Fake.Messages(jid, limit)
	}
	return s.page, nil
}

// A send made while the server replays the backlog stays at the foot: the
// backlog's messages are older, and arrive after it.
func TestBacklogArrivingAfterASendGoesAboveIt(t *testing.T) {
	if !gtk.InitCheck() {
		t.Skip("no display")
	}
	const jid = "a@s.whatsapp.net"
	b := &storedPage{Fake: client.NewFake(), jid: jid, page: []client.Message{
		{ID: "old1", ChatJID: jid, Text: "old 1", TS: 1000, Status: client.MessageStatusRead},
		{ID: "old2", ChatJID: jid, Text: "old 2", TS: 1100, Status: client.MessageStatusRead},
	}}
	cv := NewConversationView(b)
	cv.Load(jid)

	cv.AppendSentMessage(client.Message{ID: "local-1", ChatJID: jid, FromMe: true, Text: "mine", TS: 5000, Status: client.MessageStatusPending})
	for _, m := range []client.Message{
		{ID: "back1", ChatJID: jid, Text: "backlog 1", TS: 1200},
		{ID: "back2", ChatJID: jid, Text: "backlog 2", TS: 1300},
	} {
		cv.appendMessage(m)
	}

	var ids []string
	for _, m := range cv.Messages() {
		ids = append(ids, m.ID)
	}
	if got, want := strings.Join(ids, ","), "old1,old2,back1,back2,local-1"; got != want {
		t.Errorf("thread reads %s, want %s", got, want)
	}
}
