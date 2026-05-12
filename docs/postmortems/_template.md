# Postmortem: [Title]

**Date:** YYYY-MM-DD
**Severity:** SEV{1|2|3}
**Duration:** HH:MM - HH:MM (X minutes)
**Author:** [Name]
**Status:** Draft | Reviewed | Complete

## Summary

One paragraph: what happened, who was impacted, how it was resolved.

## Impact

- Users affected: [number or percentage]
- Error rate during incident: [X%]
- Revenue impact: [if applicable]
- Data loss: [yes/no, details]

## Timeline (all times UTC)

| Time | Event |
|------|-------|
| HH:MM | Alert fired: [alert name] |
| HH:MM | On-call acknowledged |
| HH:MM | Root cause identified |
| HH:MM | Fix deployed |
| HH:MM | Metrics returned to normal |
| HH:MM | Incident declared resolved |

## Root cause

Detailed technical explanation. What broke and why.

## Detection

How was the incident detected? Alert? Customer report? Manual observation?

Was detection fast enough? If not, what monitoring gap existed?

## Resolution

What specific action resolved the incident? Rollback? Config change? Scale-up?

## What went well

- [e.g., Alerts fired within 2 minutes]
- [e.g., Rollback was clean and fast]

## What went poorly

- [e.g., Runbook was outdated]
- [e.g., Took 10 minutes to find the right dashboard]

## Action items

| Action | Owner | Due date | Status |
|--------|-------|----------|--------|
| [Fix the root cause permanently] | [Name] | YYYY-MM-DD | TODO |
| [Add missing alert] | [Name] | YYYY-MM-DD | TODO |
| [Update runbook] | [Name] | YYYY-MM-DD | TODO |
| [Add chaos test for this scenario] | [Name] | YYYY-MM-DD | TODO |

## Lessons learned

What should we remember? What assumption was wrong?

## References

- [Link to incident channel]
- [Link to relevant PR/commit]
- [Link to dashboard during incident]
