# Clarifications Needed: Fix Overlay During Blocked App Usage

**Feature**: [spec.md](spec.md)  
**Created**: 2026-02-18

## Question 1: App Backgrounding Behavior

**Context**: Edge case #4 in the specification asks: "How does the system handle app backgrounding? If the user backgrounds the blocked app and then returns to it, should this be treated as a new session or continuation of the same session?"

**What we need to know**: When a user backgrounds a blocked app (e.g., presses home button, switches to another app) and then returns to the same blocked app later, should the system:
- Treat it as a continuation of the same session (overlay continues to appear at intervals based on when the initial overlay was shown)
- Treat it as a new session (overlay appears immediately when returning, then continues at intervals)

**Suggested Answers**:

| Option | Answer | Implications |
|--------|--------|--------------|
| A | Continuation of same session | If user backgrounds for 5 minutes and returns, overlay timing continues from when they left. More consistent with "during usage" concept - user is still in the same usage session. |
| B | New session (immediate overlay on return) | If user backgrounds and returns, overlay appears immediately as if opening the app fresh. Provides immediate reminder when user returns to blocked app. |
| C | Time-based: Continuation if < X minutes, new session if > X minutes | If user backgrounds briefly (< 5 minutes), treat as continuation. If backgrounded longer (> 5 minutes), treat as new session with immediate overlay. Balances both approaches. |
| Custom | Provide your own answer | Explain your preferred behavior |

**Your choice**: _[Wait for user response]_

---

## Notes

- Based on current code analysis, the system tracks sessions by foreground app package name. When a user returns to the same blocked app, if session state is preserved, it would naturally be continuation. However, the question is whether this is the desired user experience.
- Option C provides a practical middle ground but adds complexity to session tracking logic.
