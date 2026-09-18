# lms_cicd_moodle_site

CI/CD for the Moodle site stack. Checked out at `cicd/moodle/site` by `lms_manifest`.

| Path | What |
|---|---|
| `image/` | site image (Apache + mod_php + Moodle tree from `lms_source_moodle`) |
| `image/source.lock` | the `lms_source_moodle` commit the image is built from |
| `.github/workflows/image.yml` | builds and pushes `ghcr.io/ftulabs/lms-moodle-site` (public) |
| `clusters/moodle-k3s` | Flux config for the cluster, reconciled from `lms-4.4` |
| `k8s/base` | mysql 8.0.46, moodle (web + cron containers), moodledata, ingress |
| `k8s/staging` | `lms-staging` on the tailnet (`http://lms.internal.example`); no email, no cron |
| `k8s/production` | `lms` namespace: the Cloudflare tunnel for ftds.online |
| `k8s/restore` | nightly-backup restore Job (manual, not reconciled by Flux) |

## How a change reaches staging

1. Push to `lms_source_moodle` `lms-4.4-staging`. Its workflow writes the new commit into
   `image/source.lock` here, on `lms-4.4-staging`.
2. That commit (or any change under `image/`) runs `image.yml`, which builds
   `lms-4.4-staging-<UTC timestamp>-src<sha>-site<sha>` and pushes it to GHCR.
3. Flux notices the newer tag within a minute, and **fluxcdbot** commits it to
   `k8s/staging/kustomization.yaml`. Staging rolls out a minute later.

Nobody edits the staging tag by hand.

## Promoting to production

Production never builds its own image. Promote the exact image that was tested on staging:
set `newTag` in `k8s/production/kustomization.yaml` on `lms-4.4` to that staging tag, via a PR.

## Credentials

All git access is by deploy key, no personal tokens:

| Secret | Where | Access |
|---|---|---|
| `lms-site-read` | cluster, flux-system | this repo, read (`lms-4.4`) |
| `lms-site-write` | cluster, flux-system | this repo, write (fluxcdbot, `lms-4.4-staging`) |
| `lms-coderunner-read` | cluster, flux-system | `lms_cicd_moodle_coderunner`, read |
| `SOURCE_MOODLE_DEPLOY_KEY` | this repo, Actions | `lms_source_moodle`, read |
| `SITE_LOCK_DEPLOY_KEY` | `lms_source_moodle`, Actions | this repo, write (source.lock bumps) |

Images are public on GHCR, so nothing needs registry credentials.
Per-namespace Secret kept out of git: `moodle-db` (MYSQL_ROOT_PASSWORD, MYSQL_USER,
MYSQL_PASSWORD, MYSQL_DATABASE).
