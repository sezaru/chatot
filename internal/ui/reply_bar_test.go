package ui

import (
	"testing"

	"github.com/diamondburned/gotk4/pkg/gtk/v4"

	"chatot/internal/client"
)

// A long multi-line message quoted in the reply bar takes one line, as the
// mockup's bar does, rather than one ellipsized line per line of the text.
func TestReplyBarQuotesOneLine(t *testing.T) {
	if !gtk.InitCheck() {
		t.Skip("no display")
	}
	c := NewComposer(client.NewFake())
	c.SetChat("a@s.whatsapp.net")
	c.StartReply(client.Message{
		ID: "m1", ChatJID: "a@s.whatsapp.net",
		Text: "# Title\n\nFirst paragraph.\n\n- one;\n- two;",
	})
	if got, want := c.quoteLabel.Label(), "# Title First paragraph. - one; - two;"; got != want {
		t.Errorf("reply bar quotes %q, want %q", got, want)
	}
}
