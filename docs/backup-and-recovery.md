# Backup and recovery

## What gets backed up

| Path | What it is |
|---|---|
| `/var/www/mapleridge` | The website |
| `/etc/nginx` | Nginx config |
| `/etc/systemd/system/nginx.service.d` | The setting that restarts Nginx after a crash |

Users, SSH and the firewall aren't in the backup because the playbook sets those up.

Cron runs `backup-site.sh` at 3:00 AM server time (UTC). It makes `site-Mon.tar.gz`, `site-Tue.tar.gz` and so on, with a checksum file next to each one. The most you could lose is one day of changes.

Run one by hand before making a big change:

```bash
sudo backup-site.sh
```

See if they've been working:

```bash
sudo journalctl -t backup-site
```

## Undo a bad change on the same server

```bash
sudo restore-site.sh                    # newest backup
sudo restore-site.sh site-Mon.tar.gz    # a certain day
```

The script checks the checksum first and stops if the file is damaged. It also saves what's there now to `/var/backups/before-restore.tar.gz`. To put that back:

```bash
sudo tar -xzf /var/backups/before-restore.tar.gz -C /
sudo systemctl restart nginx
```

A restore replaces files, but it doesn't delete files that were added after the backup.

## The server is gone

1. `aws/launch.sh web02`
2. Copy the files over and run the playbook (steps 4 to 6 in [setup.md](setup.md)).
3. `sudo restore-site.sh`
4. Open the new IP address and check that the site is right.
5. `aws/alarms.sh NEW_INSTANCE_ID`, or the alarms will still be watching the old server.
6. Terminate the old server if it still exists.

With a real domain you'd also point DNS at the new address.

This took 2 minutes 24 seconds in my test, but I had the commands ready. A real one would take longer.
