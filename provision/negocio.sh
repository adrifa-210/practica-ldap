#!/bin/bash
printf "nameserver 8.8.8.8\nnameserver 1.1.1.1\n" > /etc/resolv.conf
echo 'Acquire::ForceIPv4 "true";' > /etc/apt/apt.conf.d/99force-ipv4
apt-get update
apt-get install -y apache2 ldap-utils curl
printf "search adrian.test\nnameserver 192.168.57.5\nnameserver 8.8.8.8\n" > /etc/resolv.conf