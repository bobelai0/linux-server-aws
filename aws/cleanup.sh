#!/bin/bash
# Deletes everything the other scripts made, including the backups.
# If it stops partway, fix the problem and run it again.
cd "$(dirname "$0")"
source settings.sh
echo "This deletes every server tagged $NAME and the bucket with all of its backups."
read -rp "Type delete to continue: " answer
[ "$answer" = delete ] || exit 1

IDS=$(aws ec2 describe-instances --filters Name=tag:Project,Values=$NAME \
  Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId' --output text)
if [ -n "$IDS" ]; then
  aws ec2 terminate-instances --instance-ids $IDS > /dev/null
  aws ec2 wait instance-terminated --instance-ids $IDS
fi

aws cloudwatch delete-alarms --alarm-names $NAME-cpu $NAME-disk $NAME-website
aws sns delete-topic --topic-arn "$TOPIC"
aws ec2 delete-security-group --group-name $NAME > /dev/null
aws ec2 delete-key-pair --key-name $NAME > /dev/null

aws iam remove-role-from-instance-profile --instance-profile-name $NAME --role-name $NAME
aws iam delete-instance-profile --instance-profile-name $NAME
aws iam delete-role-policy --role-name $NAME --policy-name $NAME
aws iam delete-role --role-name $NAME

# versioning is on, so old versions and delete markers have to go before the bucket can
for kind in Versions DeleteMarkers; do
  aws s3api list-object-versions --bucket "$BUCKET" --query "$kind[].[Key,VersionId]" --output text | tr -d '\r' |
  while read -r key version; do
    [ -n "$version" ] && aws s3api delete-object --bucket "$BUCKET" --key "$key" --version-id "$version" > /dev/null
  done
done
aws s3api delete-bucket --bucket "$BUCKET"

echo "Anything still tagged (terminated servers and their disks show up for a while):"
aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=$NAME --query 'ResourceTagMappingList[].ResourceARN' --output text
