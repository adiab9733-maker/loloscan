# Progress

| Date | Milestone | State |
|---|---|---|
| 2026-12-15 | Phase 1 foundation (scanner, filters, OCR, PDF, library, backend) | Done |
| 2026-12-15 | Rebrand to LoloScan (identity, icons, splash, ids, docs) | Done |
| 2026-12-15 | 1.2.0: migration center, cloud storage (7 providers), backup/restore, sync, storage manager, account | Done |
| 2026-12-15 | 1.3.0: on-demand OCR languages, Supabase fixes and live tests, 26.8 MB ARM64 APK | Done |
| 2026-12-15 | 1.3.1: scan review screen, draft kept until saved, save errors on Home, exit confirmation, orphan cleanup, 3000 px page cap | Done |
| 2026-12-15 | 1.3.2: crops shown before saving, editor from the camera, detector fixes (dilation, 4% floor, 512 px, frame-filling declined), clearer overlay | Done |
| next | Phase 2: signatures, watermarks, annotations, PDF viewer, OCR exports, sync + Google/Apple sign-in, billing, encrypted vault, AI tasks, ID photo studio | Planned |
| later | Phase 3: OpenCV/ONNX vision, handwriting, PDF text editing/forms, sharing/teams, cloud drives, admin dashboard, desktop/web | Planned |

Not yet present (so not branded): onboarding screens, dedicated login/registration
screens (sign-in is a dialog in Settings), notifications, home-screen widgets and
shortcuts, website, admin dashboard. They must use `Brand` when built.

Quality gates at last update: `flutter analyze` 0 issues · app tests all passing ·
backend ruff clean · backend tests all passing.
