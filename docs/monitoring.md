# Monitoring

EC2 sends CPU usage to CloudWatch by itself. It can't see inside the server, so `health-check.sh` runs every minute and sends two more numbers:

- `DiskUsedPercent`: how full the main disk is.
- `WebsiteUp`: 1 if Nginx answers on localhost, 0 if it doesn't.

## When an alarm goes off

**Website**

```bash
systemctl status nginx
sudo nginx -t                            # is there a mistake in the config?
sudo journalctl -u nginx -n 30
sudo systemctl start nginx
```

If you can't sign in at all, look at the instance in the EC2 console. No data also counts as down, so this alarm goes off if the whole server dies.

**Disk**

```bash
df -h
sudo du -xh / 2>/dev/null | sort -h | tail -20
```

Logs and old packages are the usual reasons (`sudo journalctl --vacuum-size=100M`, `sudo apt autoremove`).

**CPU**

```bash
uptime
top
```

Find out what the process is before stopping it.

## Testing the alarms

I did all three at once on web01:

```bash
sudo systemctl stop nginx
sudo fallocate -l 3G /var/tmp/fill.img
for i in 1 2; do nohup nice -n 19 timeout 780 sh -c "while :; do :; done" & done
```

![Website and disk](screenshots/cloudwatch-website.png)

![CPU](screenshots/cloudwatch-cpu.png)

**The CPU alarm was wrong the first time.** I set it to one 5 minute period, but it went off 1 min 46 s after I started the loops. The average it used was 90%, even though the CPU had been mostly idle for the first part of those 5 minutes. I think it only had the newest readings when it checked. That would mean an email for every short spike, so I changed it to two periods in a row and tested again. It took 6 min 27 s, which is closer to what I wanted.

EC2 only sends CPU every 5 minutes for free, so this alarm is always going to be slower than the other two.

`WebsiteUp` checks from inside the server, so it wouldn't notice if the security group or UFW blocked port 80. A Route 53 health check would test it from outside.

The alarm history from AWS is in [alarms.txt](../evidence/alarms.txt).
