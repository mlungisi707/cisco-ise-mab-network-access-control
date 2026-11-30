#!/usr/bin/env bash
# wsl-test-client.sh
#
# The exact commands typed in an Ubuntu (WSL) terminal to act as a MAB "switch" for Cisco ISE.
# This is a reference, not a script to run in one go: run one stage at a time.
#
# Network device registered in ISE : WSL-Test-Switch, 192.168.254.11/32 (Cisco Secure Client VPN address)
# RADIUS server used               : ise-1, 10.10.20.77, UDP 1812
# Test MACs                        : AA-BB-CC-00-00-01 (corporate), AA-BB-CC-00-00-02 (guest)
# The RADIUS shared secret is never written in this file: it is typed once at the prompt in stage 3.
# Nothing was rejected by the platform. radclient prints "Expected Access-Accept got Access-Reject"
# whenever the answer is a reject; that is the tool's own wording, not an error.


# ---------------------------------------------------------------------------
# Stage 1 - install the RADIUS test tool (provides radclient)
# ---------------------------------------------------------------------------
sudo apt update && sudo apt install -y freeradius-utils


# ---------------------------------------------------------------------------
# Stage 2 - confirm the VPN address (must print 192.168.254.11)
# ---------------------------------------------------------------------------
ip -br a | grep 192.168.254


# ---------------------------------------------------------------------------
# Stage 3 - read the shared secret into a variable (nothing is shown while typing)
# ---------------------------------------------------------------------------
read -s -p "RADIUS secret: " RADSECRET; echo


# ---------------------------------------------------------------------------
# Stage 4 - guest laptop (MAC AA-BB-CC-00-00-02)
#   -x  print the packets   -t 3  wait 3 seconds   -r 1  one try
# ---------------------------------------------------------------------------
printf 'User-Name = "aabbcc000002"\nUser-Password = "aabbcc000002"\nCalling-Station-Id = "AA-BB-CC-00-00-02"\nService-Type = Call-Check\nNAS-Port-Type = Ethernet\nNAS-IP-Address = 192.168.254.11\n' | radclient -x -t 3 -r 1 10.10.20.77:1812 auth "$RADSECRET"


# ---------------------------------------------------------------------------
# Stage 5 - corporate laptop (MAC AA-BB-CC-00-00-01)
# ---------------------------------------------------------------------------
printf 'User-Name = "aabbcc000001"\nUser-Password = "aabbcc000001"\nCalling-Station-Id = "AA-BB-CC-00-00-01"\nService-Type = Call-Check\nNAS-Port-Type = Ethernet\nNAS-IP-Address = 192.168.254.11\n' | radclient -x -t 3 -r 1 10.10.20.77:1812 auth "$RADSECRET"


# ---------------------------------------------------------------------------
# What to expect
# ---------------------------------------------------------------------------
# New rule saved, catch-all rule enabled : stage 4 = Access-Accept, stage 5 = Access-Accept
# Catch-all rule disabled                : stage 4 = Access-Reject, stage 5 = Access-Accept
# AA-BB-CC-00-00-01 moved to GuestEndpoints : stage 5 = Access-Reject
# "No reply from server"                 : ISE does not know the sender address (check stage 2 against the
#                                          network device entry, then ISE RADIUS Drops)
#
# ---------------------------------------------------------------------------
# Verification (in ISE, not in WSL)
# ---------------------------------------------------------------------------
# Operations > RADIUS > Live Logs  : newest row = the request just sent; open its Details icon
#   Overview > Authorization Policy : which rule matched
#   Overview > Authorization Result : PermitAccess or DenyAccess
#   Steps                          : 22037 Authentication Passed, then 15016 selected profile, 11002 Accept or 11003 Reject
