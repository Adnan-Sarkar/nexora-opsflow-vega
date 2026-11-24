#!/usr/bin/env bash
# Installs Java 21 and Jenkins (LTS) on Ubuntu. Docker Engine comes from provision-docker.sh (runs earlier). Safe to run more than once.
# Jenkins steps follow https://www.jenkins.io/doc/book/installing/linux/
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "==> Installing Java 21 and git"
apt-get update -y
apt-get install -y fontconfig openjdk-21-jre git wget ca-certificates

# Docker must already be installed by provision-docker.sh (docker-ce; docker.io would conflict with it).
command -v docker >/dev/null 2>&1 || { echo 'ERROR: Docker not found - run the docker provisioner first' >&2; exit 1; }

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

echo "==> Starting services"
systemctl enable --now docker
systemctl enable jenkins
systemctl restart jenkins

echo "==> Checks"
java -version
docker --version
systemctl is-active jenkins
