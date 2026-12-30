#!/bin/bash
set -eu
ufw default deny incoming
ufw default allow outgoing
for spec in 22/tcp 53/udp 53/tcp 80/tcp 21/tcp 40000:40100/tcp 25/tcp 110,143,993,995/tcp; do
  ufw allow in on enp0s8 from 192.168.49.0/24 to 192.168.49.18 port "${spec%/*}" proto "${spec#*/}"
done
ufw enable
ufw status verbose
