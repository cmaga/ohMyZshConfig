#!/bin/sh
# ticket-provider stand-in: records every call; the ready queue is always empty, and every ticket is in the column $TICKET_COLUMN holds, when it exists
printf '%s\n' "$*" >> "$TICKET_LOG"
[ "$1" = column ] && [ -f "$TICKET_COLUMN" ] && cat "$TICKET_COLUMN"
exit 0
