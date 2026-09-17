# lms_cicd_moodle_site

CI/CD for the Moodle site stack. Checked out at `cicd/moodle/site` by `lms_manifest`.

| Path | What |
|---|---|
| `image/` | site image (Apache + mod_php + Moodle tree from `lms_source_moodle`) |
| `.github/workflows/image.yml` | builds `ghcr.io/ftulabs/lms-moodle-site`, pins the tag into `k8s/<env>/` |
| `k8s/base` | mysql 8.0.46, moodle (web + cron containers), moodledata, ingress |
| `k8s/staging` | `lms-staging` on the tailnet (`http://lms.internal.example`); no email, no cron |
| `k8s/restore` | nightly-backup restore Job (manual, not reconciled by Flux) |

Branches: `lms-4.4-staging` deploys to staging, `lms-4.4` to production.

Secrets kept out of git, per namespace: `moodle-db` (MYSQL_ROOT_PASSWORD, MYSQL_USER,
MYSQL_PASSWORD, MYSQL_DATABASE) and `ghcr-pull` (registry pull credential).
Repository secret: `SOURCE_MOODLE_TOKEN`, a fine-grained token with contents:read on
`lms_source_moodle` only (org deploy keys are disabled). Until it exists, `image/build-on-host.sh`
builds the identical tag from the same commits on a Docker host.
