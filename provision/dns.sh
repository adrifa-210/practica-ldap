#!/bin/bash
printf "nameserver 8.8.8.8\nnameserver 1.1.1.1\n" > /etc/resolv.conf
echo 'Acquire::ForceIPv4 "true";' > /etc/apt/apt.conf.d/99force-ipv4
apt-get update
apt-get install -y bind9 dnsutils

cat > /etc/bind/named.conf.local <<'EOF'
zone "adrian.test" {
  type master;
  file "/etc/bind/db.adrian.test";
};
zone "57.168.192.in-addr.arpa" {
  type master;
  file "/etc/bind/db.192.168.57";
};
EOF

cat > /etc/bind/db.adrian.test <<'EOF'
$TTL 86400
@   IN SOA dns.adrian.test. admin.adrian.test. ( 1 3600 600 604800 86400 )
@       IN NS dns.adrian.test.
dns     IN A 192.168.57.5
negocio IN A 192.168.57.7
ldap    IN A 192.168.57.8
EOF

cat > /etc/bind/db.192.168.57 <<'EOF'
$TTL 86400
@   IN SOA dns.adrian.test. admin.adrian.test. ( 1 3600 600 604800 86400 )
@   IN NS dns.adrian.test.
5   IN PTR dns.adrian.test.
7   IN PTR negocio.adrian.test.
8   IN PTR ldap.adrian.test.
EOF

named-checkconf && systemctl restart bind9