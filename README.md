# Linux Server on AWS: Hardening, Monitoring, and Backups

One Ubuntu server on EC2 that runs a small website with Nginx. The website is for a made-up company called Maple Ridge, and it's plain on purpose. The project is about everything around it:

- **Hardening:** separate users, limited sudo, SSH keys only and a firewall.
- **Backups:** a Bash script saves the site and its config to S3 every night. I restored it onto a brand new server to make sure it works.
- **Monitoring:** CloudWatch emails me if the CPU, the disk or the website has a problem. I caused all three to test it.

## How it fits together

```mermaid
flowchart LR
    V["Visitors"] -- "port 80" --> SG
    ME["My PC"] -- "port 22, SSH key" --> SG
    subgraph AWS["AWS, us-east-2"]
        SG["Security group"] --> EC2
        subgraph EC2["EC2 t3.micro, Ubuntu 24.04"]
            UFW["UFW"] --> NGINX["Nginx<br>(systemd)"]
            CRON["cron"] --> BK["backup-site.sh<br>every night"]
            CRON --> HC["health-check.sh<br>every minute"]
            HC -. checks .-> NGINX
        end
        BK --> S3["S3 bucket<br>private, versioned"]
        HC --> CW["CloudWatch<br>3 alarms"]
        EC2 -- CPU --> CW
        CW --> SNS["SNS"]
    end
    SNS --> MAIL["Email"]
```

There are no AWS keys on the server. It uses an IAM role to reach S3 and CloudWatch.

## Hardening

| | Before | After |
|---|---|---|
| Firewall (UFW) | Off | Only 22 and 80 allowed in |
| SSH as root | Allowed with a key | Not allowed |
| SSH with a password | Off | Off |
| Who can use SSH | Any user | `sysadmin` and `webeditor` |
| Login tries per connection | 6 | 3 |

The security group also only allows SSH from my IP address. UFW repeats some of that, but it still protects the server if someone changes the security group by mistake.

| User | Can do |
|---|---|
| `sysadmin` | Everything, through sudo |
| `webeditor` | Edit the website, check the Nginx config and reload Nginx |

When I tried to stop Nginx or read `/etc/shadow` as `webeditor`, it was refused. Signing in as root, as the default `ubuntu` user or with the wrong key was refused too. [Test output](evidence/access.txt), [settings before and after](evidence/hardening.txt)

If Nginx crashes, systemd starts it again. I killed it with `kill -9` and it was back 8 seconds later. After a reboot, Nginx and the firewall both start on their own. [Test output](evidence/nginx-restart-and-rerun.txt)

## Backups

There's one backup per weekday, so each one gets replaced a week later. The bucket has versioning on, so replaced copies stay for another 30 days.

The server can save and read backups but it can't delete them, turn off versioning or see any other bucket. If someone broke into the server they couldn't wipe the backups. [Policy](aws/role-policy.json), [what got denied](evidence/backup-and-role.txt)

**Restore test:** I changed the website, backed it up, then launched a second server with nothing on it.

| Step | Time since launch |
|---|---|
| Playbook finished, starter page showing | 2 min 16 s |
| Backup restored, my change is back | 2 min 24 s |

All of the Nginx config and website files had the same checksums on both servers. I also gave the restore script a damaged backup, and it stopped before changing anything. [Test output](evidence/restore.txt), [restore steps](docs/backup-and-recovery.md)

![The website on the second server](docs/screenshots/restored-site.jpg)

## Monitoring

| Alarm | Goes off when | How I tested it | Time until the alarm |
|---|---|---|---|
| Website | It doesn't answer for 2 minutes | Stopped Nginx | 2 min 48 s |
| Disk | Over 80% full for 2 minutes | Made a 3 GB file, which took it from 44% to 88% | 2 min 58 s |
| CPU | Average over 80% in two 5 minute periods in a row | Ran two endless loops | 6 min 27 s |

The CPU alarm only needed one period at first, and it went off after 1 min 46 s. A short spike would have sent an email for nothing, so I changed it and tested it again.

AWS sends an email for each alarm, and another when it goes back to normal. [monitoring.md](docs/monitoring.md) explains what each alarm means and what to check.

![CloudWatch graphs during the test](docs/screenshots/cloudwatch-website.png)

## Files

| Folder | What's in it |
|---|---|
| [aws](aws) | Scripts to create the AWS parts, launch a server, add alarms and delete everything |
| [ansible](ansible) | The playbook that sets up the server |
| [scripts](scripts) | Backup, restore and health check |

Running the playbook a second time changes nothing, so it's safe to run again.

## Setting it up

The steps are in [setup.md](docs/setup.md). It's about 2 cents an hour for the server and its IP address, and pennies for the rest. When you're done, `./aws/cleanup.sh` deletes everything it made, including the backups.

## What's missing

- It's HTTP only. HTTPS needs a domain name, and I didn't buy one for this. Certbot would be the next step.
- There's no alarm for a failed backup. The script writes failures to the system log, but nobody gets an email. That's the first thing I'd add.
- `sysadmin` doesn't need a password for sudo, so whoever has that SSH key has full control.
- It's one server. If it goes down, the site is down until someone does the restore.
