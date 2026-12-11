# Create the certificate
$cert = New-SelfSignedCertificate -DnsName "CAPI2 HTTPS Timeout"

# Export the certificate as a file
Export-Certificate -Cert $cert -FilePath "capi2-https-timeout.crt"

# Export the PFX for the server
$pwd = ConvertTo-SecureString -String "password123" -Force -AsPlainText
Export-PfxCertificate -Cert $cert -FilePath "capi2-https-timeout.pfx" -Password $pwd
