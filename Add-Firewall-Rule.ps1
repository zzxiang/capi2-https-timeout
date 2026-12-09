# Need Administrator privilige
netsh advfirewall firewall add rule name="CAPI2 HTTPS Timeout - Block Outbound" dir=out action=block remoteip=any profile=any enable=yes
