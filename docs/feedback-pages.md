# Feedback pages

The feedback docs are shared as two private claude.ai pages, so the LotJ staff
and the MudForge owner always see the latest version at the same link without
the repository being public.

| Page | Built from | Artifact |
|---|---|---|
| LotJ Feedback | `lotj-feedback.md`, `lotj-questions.md`, `lotj-admin-requests.md` | slug `59307779-8e3f-467c-a1ce-91f496d2b70d` |
| MudForge Feedback | `mudforge-feedback.md`, `mudforge-questions.md` | slug `0e2ba3a3-b5ff-4e95-b18a-927c5596b914` |

Images live in `docs/feedback/img/` and are referenced from the docs as
`feedback/img/<name>`.

## Update a page after editing the docs

1. `python scripts/docs/build_feedback_pages.py` writes `dist/feedback/lotj/` and `dist/feedback/mudforge/`.
2. Republish each folder to its artifact (same slug, so the link stays): `index.html` plus every file in `img/`.

Who can open a page is set by the owner on claude.ai (Share), not from the repository.
