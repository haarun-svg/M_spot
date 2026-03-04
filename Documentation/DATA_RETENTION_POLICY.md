# Data Retention Policy (MVP)

## Study spots

- `approved` spots: retained while publicly active.
- `pending` spots: retained until moderation decision.
- `rejected` spots: retained for 30 days, then eligible for purge.
- `removed` spots: retained for 90 days for abuse/audit investigations, then eligible for purge.

## Reports

- Reports are retained for 180 days to support abuse trend analysis and moderation audits.
- Reports older than retention window are eligible for batch deletion.

## Photos

- Photos linked to active spots are retained while spot is retained.
- Orphaned photos are removed by scheduled cleanup (`cleanupOrphanedPhotos`) after grace period.

## Moderation audit

- Moderation audit entries are retained for at least 180 days.
- Audit data can be exported before archival deletion for compliance review.
