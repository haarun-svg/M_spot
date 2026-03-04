# Rollback and Incident Response

## Trigger conditions

- Elevated 5xx rates for submission/report/moderation APIs.
- Critical crash spike in mobile release.
- Moderation queue growth beyond operational threshold.

## Immediate response steps

1. Acknowledge alert in on-call channel.
2. Identify blast radius (mobile, admin, backend).
3. If backend regression is confirmed:
   - Roll back to prior known-good functions deployment.
   - Verify health endpoint and core smoke checks.
4. If client regression is confirmed:
   - Pause rollout in TestFlight/Internal track.
   - Keep backend stable and communicate hold.

## Rollback checklist

- Capture failing release candidate hash.
- Re-deploy previous release candidate for impacted service.
- Confirm post-rollback metrics recover.
- Publish status update to team channel.

## Post-incident process

- Document root cause within 24 hours.
- Add corrective action tasks to backlog.
- Update SOP/alerts if detection or response gaps were found.
