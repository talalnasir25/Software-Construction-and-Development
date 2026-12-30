# Progress

What is finished, how it was checked, and what comes next. The steps are described in [PLAN.md](PLAN.md).

## Approvals (30 December 2026)

- Plan approved, with Qwen 3.5 9B as the AI model. Fallbacks only if needed: Gemma 4 E4B, then Qwen 3.5 4B.
- Firewall rule "Carp backend (home network only)", TCP port 3000, private network. Added and checked.
- Cloudflare quick tunnel. Approved, runs only when it is started.
- Everything is installed in `D:\SCD-Mobile-App`, nothing new on C:.
- No Gemini key was given, so the cloud backup is not built.

## Steps

| Step | Status | How it was checked |
|---|---|---|
| 1. Save the carpool version | Done | Tag `carpool-demo` opens the old code, work is on branch `ride-booking`, nothing pushed |
