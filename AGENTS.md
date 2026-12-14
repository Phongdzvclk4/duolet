# Project instructions

- Read README.md and docs/HANDOFF.md before changing code.
- Keep a feature-first structure. Do not add code generation or generic layers without a concrete need.
- Default is explicit local DEMO_MODE=true. Never silently fall back to demo after a Firebase error.
- Keep all user-facing text in Vietnamese and handle loading, empty, error, retry.
- Pair/unpair and streak writes must use trusted backend transactions, with idempotency and a fixed server-side day boundary.
- DEMO_MODE local simulations use one serialized file snapshot and a UTC+7 test clock; this is explicitly not backend enforcement. Keep demo data/roles/clock out of Firebase mode.
- Client route guards are UX only; Firestore/Storage rules enforce authorization.
- Run dart format lib test, flutter analyze, flutter test for application logic changes.
- Update docs/HANDOFF.md with completed work, verification, and remaining work.
- Never commit service account keys, signing material, APNs keys, tokens, or local.properties.
