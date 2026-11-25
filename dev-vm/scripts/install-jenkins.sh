#!/usr/bin/env bash
# Installs Java 21, git and Jenkins (LTS) on Ubuntu (reuses Docker from provision-docker.sh). Safe to run more than once.
# Jenkins steps follow https://www.jenkins.io/doc/book/installing/linux/
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "==> Installing Java 21 and git"
apt-get update -y
apt-get install -y fontconfig openjdk-21-jre git wget ca-certificates

echo "==> Adding the Jenkins LTS apt repository"
mkdir -p /etc/apt/keyrings
wget -qO /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" > /etc/apt/sources.list.d/jenkins.list

echo "==> Installing Jenkins"
apt-get update -y
apt-get install -y jenkins

echo "==> Letting Jenkins and the vagrant user run Docker"
usermod -aG docker jenkins
usermod -aG docker vagrant

echo "==> Granting Jenkins least-privilege access to k3s (DEV deploy)"
echo 'jenkins ALL=(ALL) NOPASSWD: /usr/local/bin/k3s' > /etc/sudoers.d/jenkins-k3s
chmod 440 /etc/sudoers.d/jenkins-k3s

echo "==> Starting services"
systemctl enable --now docker
systemctl enable jenkins
systemctl restart jenkins

echo "==> Checks"
java -version
docker --version
systemctl is-active jenkins