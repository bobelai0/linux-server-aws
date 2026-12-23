#!/bin/bash
# Backs up the website and its config to S3. Cron runs this every night as root.
# There's one file per weekday, so Monday's backup replaces last Monday's.
# The bucket has versioning on, so replaced files are kept for another 30 days.
set -euo pipefail
source /etc/default/site-backup   # BUCKET and AWS_DEFAULT_REGION
export AWS_DEFAULT_REGION

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'logger -t backup-site "FAILED on line $LINENO"' ERR

file=site-$(date +%a).tar.gz
tar -czf "$work/$file" -C / etc/nginx etc/systemd/system/nginx.service.d var/www/mapleridge
(cd "$work" && sha256sum "$file" > "$file.sha256")

/snap/bin/aws s3 cp "$work/$file" "s3://$BUCKET/backups/$file" --only-show-errors
/snap/bin/aws s3 cp "$work/$file.sha256" "s3://$BUCKET/backups/$file.sha256" --only-show-errors

logger -s -t backup-site "saved $file ($(stat -c %s "$work/$file") bytes)"
