# Moderation SOP / Runbook

## Daily moderation workflow

1. Sign in to admin panel with allowlisted account.
2. Review pending queue oldest-first.
3. Inspect detail panel, map preview, and moderation flags.
4. Apply decision:
   - Approve if spot is valid and in scope.
   - Reject with reason when content is invalid/duplicate.
   - Remove with reason for severe violations.
5. Confirm audit entry appears in moderation audit panel.

## Decision guidance

- `profanityFlagged`: verify title/notes readability and context.
- `potentialDuplicate`: check nearby existing spots before approving.
- `outOfBounds`: reject if outside UMich + downtown scope.
- `imageFlagged`: keep pending/reject unless image is clearly acceptable.

## Escalation

- If unsure, leave item pending and add note in team channel.
- Escalate legal/safety concerns immediately to moderation lead.

## SLA targets

- Standard pending queue items: review within 24 hours.
- Flagged items: review within 8 hours.
