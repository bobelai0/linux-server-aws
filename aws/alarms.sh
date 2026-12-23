#!/bin/bash
# Creates (or updates) the three alarms for one server. Usage: ./alarms.sh i-0123456789abcdef0
set -euo pipefail
cd "$(dirname "$0")"
source settings.sh
ID=$1
common=(--dimensions "Name=InstanceId,Value=$ID" --alarm-actions "$TOPIC" --ok-actions "$TOPIC")

# Two periods, because with one it went off after less than 2 minutes of high CPU
aws cloudwatch put-metric-alarm --alarm-name $NAME-cpu "${common[@]}" \
  --alarm-description "CPU over 80% two readings in a row" \
  --namespace AWS/EC2 --metric-name CPUUtilization --statistic Average \
  --period 300 --evaluation-periods 2 --threshold 80 --comparison-operator GreaterThanThreshold

# these two come from health-check.sh every minute
aws cloudwatch put-metric-alarm --alarm-name $NAME-disk "${common[@]}" \
  --alarm-description "Disk over 80% full" \
  --namespace LinuxServerLab --metric-name DiskUsedPercent --statistic Maximum \
  --period 60 --evaluation-periods 2 --threshold 80 --comparison-operator GreaterThanThreshold

# no data also counts as down, so this goes off if the whole server dies
aws cloudwatch put-metric-alarm --alarm-name $NAME-website "${common[@]}" \
  --alarm-description "Website not answering for 2 minutes" \
  --namespace LinuxServerLab --metric-name WebsiteUp --statistic Minimum \
  --period 60 --evaluation-periods 2 --threshold 1 --comparison-operator LessThanThreshold \
  --treat-missing-data breaching
