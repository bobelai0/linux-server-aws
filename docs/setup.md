# Setup

You need the AWS CLI, signed in to an account you can create things in, and Bash. On Windows I used Git Bash.

1. Make an SSH key for each user. Keep the private ones out of this folder.

   ```bash
   ssh-keygen -t ed25519 -f ~/.ssh/sysadmin
   ssh-keygen -t ed25519 -f ~/.ssh/webeditor
   mkdir ansible/keys
   cp ~/.ssh/sysadmin.pub ~/.ssh/webeditor.pub ansible/keys/
   ```

2. Create the bucket, role, email alerts and security group. SSH is only allowed from the address you run this from.

   ```bash
   cd aws
   ./create.sh you@example.com ../ansible/keys/sysadmin.pub
   ```

   Click the link in the email from AWS, or the alerts won't be sent.

3. Launch a server. It prints the name, instance ID and IP address.

   ```bash
   ./launch.sh web01
   ```

4. Copy the files over and sign in. The first time it's as `ubuntu`, because the other users don't exist yet.

   ```bash
   cd ..
   scp -i ~/.ssh/sysadmin -r ansible scripts ubuntu@SERVER_IP:
   ssh -i ~/.ssh/sysadmin ubuntu@SERVER_IP
   ```

5. On the server, wait for the first boot to finish and run the playbook. The bucket is `linux-server-lab-` and your account number.

   ```bash
   cloud-init status --wait
   cd ansible
   ansible-playbook site.yml -e backup_bucket=YOUR_BUCKET
   ```

   Ansible doesn't run on Windows, so the playbook runs on the server itself.

6. **Before you close that window**, open a second one and make sure this works. After the playbook, `ubuntu` can't sign in anymore.

   ```bash
   ssh -i ~/.ssh/sysadmin sysadmin@SERVER_IP
   ```

7. Back on your PC, add the alarms:

   ```bash
   aws/alarms.sh INSTANCE_ID
   ```

## Deleting everything

```bash
aws/cleanup.sh
```

It asks first, then deletes the servers, bucket, backups, role, alarms, security group and key. At the end it lists anything that's still tagged. When I ran it, the only things left on that list were the terminated servers and their disks, which AWS clears by itself. Look at Billing the next day too.

## Things that got in my way

- **"Explicit deny in a service control policy":** my account only allows one region, and I had started with a different one. The error looks like missing permissions, but the policy is set above the account, so no IAM change would fix it. The fix was using us-east-2.
- **Creating the bucket:** outside us-east-1, `create-bucket` needs a `LocationConstraint`.
- **SSH settings that don't apply:** sshd uses the first value it finds. Ubuntu's cloud image has its own `50-cloud-init.conf`, so mine is named `00-hardening.conf` to load before it. `sudo sshd -T` shows what's really in effect.
- **Git Bash changes paths:** it turns `/aws/service/...` into a Windows path. `MSYS_NO_PATHCONV=1` in `settings.sh` stops that.
