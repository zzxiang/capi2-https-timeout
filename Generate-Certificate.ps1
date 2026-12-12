# Create the certificate
$cert = New-SelfSignedCertificate -DnsName "Zhixiang.CAPI2-HTTPS-Timeout"

# Export the certificate as a file
Export-Certificate -Cert $cert -FilePath "Zhixiang.CAPI2-HTTPS-Timeout.crt"

# Export the PFX for the server
$pwd = ConvertTo-SecureString -String "password123" -Force -AsPlainText
Export-PfxCertificate -Cert $cert -FilePath "Zhixiang.CAPI2-HTTPS-Timeout.pfx" -Password $pwd
