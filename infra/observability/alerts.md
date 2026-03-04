# Alerting Plan

## Function failure alerts

- Alert: `submitSpot` 5xx rate >= 2% for 10 minutes.
- Alert: `reportSpot` 5xx rate >= 2% for 10 minutes.
- Alert: `moderateSpot` 5xx rate >= 1% for 10 minutes.
- Alert: `approvedSpots` p95 latency > 2000ms for 15 minutes.
- Alert: `cleanupOrphanedPhotos` scheduled run failure.

## Moderation backlog alerts

- Alert: pending queue size > 150 for 30 minutes.
- Alert: pending queue oldest item age > 24h.
- Alert: moderation audit write failures > 0 in 15 minutes.

## Delivery channels

- Primary: on-call Slack channel.
- Secondary: email distribution list for moderation + backend owners.
- Escalation: pager after 15 minutes unresolved critical alerts.
