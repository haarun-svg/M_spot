# Crash and Error Tracking Dashboards

## Dashboard: Mobile app health

- Source: analytics/crash feed from production mobile builds.
- Panels:
  - crash-free sessions by platform (iOS / Android)
  - top fatal stack traces (24h, 7d)
  - top non-fatal error groups (24h, 7d)
  - submit/report failure rates

## Dashboard: Cloud Functions reliability

- Source: Functions logs + invocation/error metrics.
- Panels:
  - invocation and error rate per function
  - p95 latency for `submitSpot`, `reportSpot`, `approvedSpots`, `moderateSpot`
  - rate-limit and App Check rejection counts
  - orphaned cleanup job success/failure counts

## Dashboard: Moderation operations

- Source: Firestore counts (`studySpots`, `moderationAudit`).
- Panels:
  - pending queue size over time
  - moderation throughput per day
  - rejection/remove rates and reason distribution
  - flagged submission trends (profanity/duplicate/oob/image)
