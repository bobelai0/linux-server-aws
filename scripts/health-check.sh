#!/bin/bash
# Sends disk usage and whether the website answers to CloudWatch. Cron runs this every minute.
source /etc/default/site-backup
export AWS_DEFAULT_REGION

token=$(curl -s -X PUT -H "X-aws-ec2-metadata-token-ttl-seconds: 60" http://169.254.169.254/latest/api/token)
id=$(curl -s -H "X-aws-ec2-metadata-token: $token" http://169.254.169.254/latest/meta-data/instance-id)

up=0
curl -fs -m 5 -o /dev/null http://localhost/ && up=1
disk=$(df --output=pcent / | tail -1 | tr -dc 0-9)

send() {
  /snap/bin/aws cloudwatch put-metric-data --namespace LinuxServerLab \
    --metric-name "$1" --value "$2" --unit "$3" --dimensions "InstanceId=$id"
}
send WebsiteUp $up None
send DiskUsedPercent "$disk" Percent
