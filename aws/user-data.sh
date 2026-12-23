#!/bin/bash
# Runs once on first boot. Ansible does the rest.
apt-get update
apt-get install -y ansible
