#!/bin/bash
# Restores the website and its config from S3. Run with sudo.
# Usage: restore-site.sh              newest backup
#        restore-site.sh site-Mon.tar.gz
set -euo pipefail
source /etc/default/site-backup
export AWS_DEFAULT_REGION

file=${1:-}
if [ -z "$file" ]; then
  file=$(/snap/bin/aws s3api list-objects-v2 --bucket "$BUCKET" --prefix backups/ \
    --query "sort_by(Contents[?ends_with(Key, '.tar.gz')], &LastModified)[-1].Key" --output text)
  file=$(basename "$file")
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
/snap/bin/aws s3 cp "s3://$BUCKET/backups/$file" "$work/" --only-show-errors
/snap/bin/aws s3 cp "s3://$BUCKET/backups/$file.sha256" "$work/" --only-show-errors
(cd "$work" && sha256sum -c "$file.sha256")   # stops here if the file is damaged

# keep a copy of what's there now, in case the backup is worse
tar -czf /var/backups/before-restore.tar.gz -C / etc/nginx etc/systemd/system/nginx.service.d var/www/mapleridge

tar -xzf "$work/$file" -C /
systemctl daemon-reload
nginx -t
systemctl restart nginx
echo "Restored $file"
