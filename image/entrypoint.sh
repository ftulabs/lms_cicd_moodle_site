#!/bin/bash
# RESTORE entrypoint: the database already holds production data, so this only
# templates config.php and waits for a restored schema. MOODLE_ROLE=cron runs the
# per-minute cron loop in the same pod instead of Apache (the moodledata PVC is RWO).
set -e
MOODLE_DIR=/var/www/html
: "${MOODLE_DATA:=/var/moodledata}"
: "${MOODLE_DB_HOST:=mysql}"
: "${MOODLE_DB_NAME:=moodle}"
: "${MOODLE_DB_USER:=moodleuser}"
: "${MOODLE_DB_PASS:?MOODLE_DB_PASS is required}"
: "${MOODLE_WWWROOT:?MOODLE_WWWROOT is required}"
: "${MOODLE_NOEMAILEVER:=true}"
: "${MOODLE_ROLE:=web}"

mkdir -p "$MOODLE_DATA"
chown www-data:www-data "$MOODLE_DATA"

echo "[entrypoint] waiting for a restored $MOODLE_DB_NAME on $MOODLE_DB_HOST ..."
# mysqli is the driver Moodle uses; the MariaDB CLI in this image rejects MySQL 8's
# self-signed TLS cert (ERROR 2026) and would report a usable database as down.
until php -r '$m=@new mysqli(getenv("MOODLE_DB_HOST"),getenv("MOODLE_DB_USER"),getenv("MOODLE_DB_PASS"),getenv("MOODLE_DB_NAME")); if($m->connect_errno) exit(1); exit(@$m->query("SELECT 1 FROM mdl_user LIMIT 1") ? 0 : 1);' 2>/dev/null; do
  sleep 5
done

cat > "$MOODLE_DIR/config.php" <<PHP
<?php
unset(\$CFG);
global \$CFG;
\$CFG = new stdClass();
\$CFG->dbtype    = 'mysqli';
\$CFG->dblibrary = 'native';
\$CFG->dbhost    = '${MOODLE_DB_HOST}';
\$CFG->dbname    = '${MOODLE_DB_NAME}';
\$CFG->dbuser    = '${MOODLE_DB_USER}';
\$CFG->dbpass    = '${MOODLE_DB_PASS}';
\$CFG->prefix    = 'mdl_';
\$CFG->dboptions = array('dbpersist'=>0,'dbport'=>'','dbsocket'=>'','dbcollation'=>'utf8mb4_unicode_ci');
\$CFG->wwwroot   = '${MOODLE_WWWROOT}';
\$CFG->dataroot  = '${MOODLE_DATA}';
\$CFG->admin     = 'admin';
\$CFG->directorypermissions = 02777;
\$CFG->maxbytes = 20480000;
$( [[ "$MOODLE_WWWROOT" == https://* ]] && echo "// TLS terminates at Cloudflare; cloudflared reaches Apache over plain http.
\$CFG->sslproxy  = true;" )
\$CFG->noemailever = ${MOODLE_NOEMAILEVER};
require_once(__DIR__ . '/lib/setup.php');
PHP
chown www-data:www-data "$MOODLE_DIR/config.php"
echo "[entrypoint] config.php written: wwwroot=$MOODLE_WWWROOT noemailever=$MOODLE_NOEMAILEVER role=$MOODLE_ROLE"

if [ "$MOODLE_ROLE" = cron ]; then
  # Off until cutover: a restored copy running scheduled tasks would act on real
  # users (notifications, pushes) in parallel with production.
  if [ "${MOODLE_CRON:-off}" != on ]; then
    echo "[cron] MOODLE_CRON=off; idle"
    exec sleep infinity
  fi
  while true; do
    start=$(date +%s)
    su -s /bin/sh www-data -c "php $MOODLE_DIR/admin/cli/cron.php" || echo "[cron] exited $?"
    sleep $(( 60 - ($(date +%s) - start) % 60 ))
  done
fi
exec apache2-foreground
