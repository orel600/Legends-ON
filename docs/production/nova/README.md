# NOVA policies V3.1 (canonical copy)

This folder is the version-controlled, canonical copy of the Legends ON production policies
(NOVA Master Rules V3.1, installed 2026-12-12 with the owners' authorization; Orel and Nir are co-owners). Documentation only:
nothing here is loaded by the game or by CI.

| Path | What |
| --- | --- |
| `MASTER_RULES_V3.1.md` | The exact text saved as the Claude Project Instructions (Sections 1-8 from the package + Section 9 retained owner decisions). Byte-identical to the saved instructions. |
| `policies/04_*.md` ... `policies/13_*.md` | The nine finalized policies referenced by the Master Rules (04, 05, 06, 07, 08, 09, 10, 11, 13). There is no 01-03 or 12 in this package. |
| `HISTORY.md` | Superseded wording (dated milestones, old header and Section 9). |
| `package/` | Provenance: the package's original Master Rules text (no Section 9), `INSTALL_FOR_MAX.txt` and `README_HE.txt`, unchanged. |
| `MANIFEST.sha256` | SHA-256 of every file above; used to verify the three copies match. |

## The three copies

1. **Repo (canonical):** `docs/production/nova/` on `main`.
2. **Shared folder (mirror for cloud threads):** `/mnt/project-files/nova-policies/v3.1/`
   (`policies/` + `MASTER_RULES_V3.1.md` package original) and
   `/mnt/project-files/nova-policies/project-instructions_V3.1_installed.md` (saved instructions text).
   Installed bundle: `/mnt/project-files/nova-policies/v3.1/installed_policies_v3.1.zip`.
3. **Claude Project Instructions:** must equal `MASTER_RULES_V3.1.md` exactly.

## Changing a policy (sync procedure)

Who: only MAX (coordinator) edits these files, and only after Orel approves the change in his own words
(a change to authority, money, LIVE or deletion rules always needs Orel; LIVE rules also need Nir).
The ZIP mirror is rebuilt from this folder with `zip -qrX` from `docs/production/`.

1. **Repo first.** Edit the file here on a docs branch, regenerate the manifest
   (`cd docs/production/nova && find . -type f ! -name MANIFEST.sha256 ! -name README.md | sort | xargs sha256sum > MANIFEST.sha256`),
   commit, merge to `main` (docs-only merge, MAX may approve per policy 11).
   Note: every push to `main` also saves Nir's group test place (`save-test-place.yml`); a docs-only push
   rebuilds the same game code. Never put `[publish]` in the head commit message.
2. **Shared folder second.** Copy the changed files to `/mnt/project-files/nova-policies/v3.1/`
   (policies) or `project-instructions_V3.1_installed.md` (instructions text), and rebuild the ZIP.
   Before overwriting, copy the old file to `/mnt/project-files/nova-policies/backup/` with a UTC timestamp.
3. **Project Instructions last.** MAX pastes `MASTER_RULES_V3.1.md` into Project settings (or gives Orel the
   exact paste text if the setting cannot be reached). Back up the previous text first, same backup folder.

## Verifying the copies match

```sh
cd docs/production/nova && sha256sum -c MANIFEST.sha256          # repo is intact
for f in policies/*.md; do cmp "$f" "/mnt/project-files/nova-policies/v3.1/$f"; done   # repo == shared folder
cmp MASTER_RULES_V3.1.md /mnt/project-files/nova-policies/project-instructions_V3.1_installed.md
```

For the Project Instructions, copy the saved text into a file and `diff` it against `MASTER_RULES_V3.1.md`.
No output from `cmp`/`diff` means the copies match.

## Rollback

- Repo: `git revert <commit>` (never reset), per policy 13.
- Project Instructions: paste back `/mnt/project-files/nova-policies/backup/project-instructions_pre-V3.1_20261212T2120Z.md`.
- Shared folder: restore the timestamped file from `/mnt/project-files/nova-policies/backup/`.
