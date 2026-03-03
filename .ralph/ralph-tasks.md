# Ralph Driver Tasks (DO NOT CHECK OFF MANUALLY)

- [x] Always read `Documentation/M_Spot_PRD.md` and `Documentation/TASKS.md` at the start of every iteration.
- [x] Implement exactly ONE unchecked task from `Documentation/TASKS.md` per iteration (in order).
- [ ] After implementing it:
  - update `Documentation/TASKS.md` by marking it ✅ and adding a 1–2 line note
  - run the test command (create minimal tests first if none exist)
  - commit with message `task: <task name>`
- [ ] Repeat until `Documentation/TASKS.md` has **0 unchecked tasks**.

NON-NEGOTIABLE COMPLETION GATE:
Only output `<promise>MSPOT_DONE_9f3c2</promise>` when:
1) `Documentation/TASKS.md` has 0 unchecked boxes
2) tests exist and pass (exit code 0)
Immediately before the promise, print:
- remaining unchecked count (must be 0)
- test command + exit code

Completion token rule:
When done, output:
<promise>MSPOT_DONE_SHA256:<sha></promise>
where <sha> is the output of:
shasum -a 256 Documentation/TASKS.md | awk '{print $1}'
Do NOT output any MSPOT_DONE token unless remaining unchecked tasks == 0 and tests pass.
