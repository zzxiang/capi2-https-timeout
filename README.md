# A Demo Related-to CAPI2 Event ID 52

This repository was created to reproduce and investigate a strange system behavior described below. It shows how to trigger a CAPI2 "Retrieve Object from Network" (Event ID 52 and the following 53) log on Windows.

## A Brief Description of the System

It is a client/server system deployed in an on-premises environment. The client runs on Windows and accesses the server via HTTPS. The server is a third-party product with self-signed certificate. Internet access from the environment is blocked.

## A Strange Behavior of the System

When the system was deployed to a new production enviornment, we observed a strange behavior: the HTTPS request sent from the client to the server often timeout, even the two machines are in the same LAN and the PING replies in 1ms.

### A Brief Explanation of the Reason

When the client accesses the server via HTTPS, the client needs to validate the server certificate. Based on the cache status of the client machine, it may triggers the Windows operating system to access Internet to update the root certificates on the machine. However, out-bounding traffic to the Internet was blocked (possiblly via firewall), so the Internet access failed with timeout. Consequently, HTTPS access to the server timeout.

## The Running Environment of This Repository

- Windows 11 Pro 26H2
- PowerShell 5.1
- .NET 10.0, except that [Client48](Client48/) targets .NET Framework 4.8

The Windows version can be checked with the following PowerShell command:

```PowerShell
Get-ComputerInfo | Select-Object OsName, OSDisplayVersion, OsHardwareAbstractionLayer
```

The PowerShell version can be checked with the following PowerShell command:

```PowerShell
$PSVersionTable
```

The .NET version was checked with the following PowerShell command.

```PowerShell
dotnet --version
```

## Steps to Reproduce the Behavior

### Launch the Server and the Client

Launch the server with *[Launch-Server.ps1](Launch-Server.ps1)*.

Launch the client on the same machine of the server. Two clients are provided in this repository: the .NET 10 client and the .NET Framework 4.8 client. The two clients with different .NET versions behave a little bit differently on timeout, which will be described later. The .NET 10 client can be lauched with *[Launch-Client.ps1](Launch-Client.ps1)*. The .NET Framework 4.8 client can be launched with *[Launch-Client48.ps1](Launch-Client48.ps1)*.

If Internet access is not blocked, the server prints messages like the following.

```plain
HTTPS Server running at https://localhost:8443/
Press Ctrl+C to stop.
Server received request at 2026-11-28T11:27:26.3025425+09:00 [GET] from [::1]:51507
Server received request at 2026-11-28T11:28:21.1362930+09:00 [GET] from [::1]:49729
```

The client prints messages like the following.

```plain
Client sending request at 2026-11-28T11:27:26.1471380+09:00
Client received response at 2026-11-28T11:27:26.3156396+09:00
<html><body><h1>Hello from the Simple Server!</h1></body></html>
Client elapsed time: 170.15 ms
```

It can be seen from the above messages that the client received the server response immediately after the request was sent.

### Block the Outbound Traffic

Run *[Add-Firewall-Rule.ps1](./Add-Firewall-Rule.ps1)* **as administrator** to add a Windows firewall rule to block all the outbound traffic from the machine. The firewall rule can be checked by the following steps.

1. Press `Windows Key + R`, type `wf.msc`,  and press **Enter** to open Windows Defender Firewall with Advanced Security.
2. Click on **Outbound Rules** in the left-hand column to view all active rules.
3. Find the "CAPI2 Event52 Demo" rule. This is the firewall rule added by *Add-Firewall-Rule.ps1*.

Try to open any website (such as `ping github.com`) to confirm that the Internet access is really blocked.

### Remove the Registry

Run *[Remove-Registry.ps1](./Remove-Registry.ps1) **as administrator**.

### Launch the Client Again

### Cleanup

Run *[Remove-Firewall-Rule.ps1](./Remove-Firewall-Rule.ps1)* **as administrator**.

Machine restart may be needed to make the Internet access really recover.

## The Group Policy related to Certificate Retrieval

### Turn off Automatic Root Certificates Update

Group Policy path

```plain
Computer Configuration →
Administrative Templates →
System →
Internet Communication Management →
Internet Communication Settings
```

Policy: Turn off Automatic Root Certificates Update

Set to Enabled to disable automatic root-certificate updates.
This stops that particular update mechanism,
but does not disable all chain-building network retrieval.

### Allow issuer certificate (AIA) retrieval during path validation

Group Policy path

```plain
Computer Configuration →
Windows Settings →
Security Settings →
Public Key Policies →
Certificate Path Validation Settings →
Network Retrieval
```

This is a checkbox rather than a standalone On/Off policy.
Select Define these policy settings,
then clear Allow issuer certificate (AIA) retrieval during path validation
to prevent downloading missing intermediate certificates through AIA.

## Another Strange Behavior: the Actual Timeout Duration is Longer Than We Set

It was because our client targeted .NET Framework 4.8. In this repository,
I created another client targeting .NET Framework 4.8 to reproduce this behavior,
and enabled network tracing for the client to invesitgate the behavior.

The .NET Framework 4.8 client enables verbose network tracing.
It writes its network trace to `network.log` in the same directory of `Client48.exe`.
