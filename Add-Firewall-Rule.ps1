# Need Administrator privilige
netsh advfirewall firewall add rule name="Zhixiang.CAPI2-HTTPS-Timeout" dir=out action=block remoteip=any profile=any enable=yes
