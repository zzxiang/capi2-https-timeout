# CAPI2 HTTPS Timeout

Reproduce an HTTPS timeout caused by a quiet Windows behavior, and watch it happen in the CAPI2 event log.

<!-- Add a link to the companion Medium article here after it is published. -->

## Overview

This repository reproduces a puzzling problem: HTTPS requests from a Windows client to a server time out, even though the two machines are on the same LAN (or the same machine) and a ping takes 1 ms.

It demonstrates two things:

1. **Certificate validation can make Windows go to the Internet.** When a client validates a server certificate, Windows may try to update its root certificates over the Internet. If outbound traffic is blocked, the HTTPS request waits until that attempt times out. The attempt appears in the CAPI2 event log as Event ID 52 ("Retrieve Object from Network"), followed by Event ID 53.
2. **The timeout you set is not always the timeout you get.** With a request timeout of 5 seconds, the .NET 10 client fails after about 5 seconds, but the .NET Framework 4.8 client fails after more than 10 seconds.

## Contents

### Projects

| Directory | Purpose |
| --- | --- |
| [Server/](Server/) | HTTPS server (.NET 10) listening on `https://localhost:8443/`. It prints the time at which each request arrives. |
| [Client/](Client/) | .NET 10 client. It sends one request with a 5-second timeout and prints how long it took. |
| [Client48/](Client48/) | .NET Framework 4.8 client. Same behavior as the .NET 10 client, and it also writes a verbose network trace to `network.log`. |

### Scripts

Scripts marked **(admin)** must be run in an elevated PowerShell (as administrator).

| Script | Purpose |
| --- | --- |
| [Bind-New-Certificate.ps1](Bind-New-Certificate.ps1) | **(admin)** Creates a self-signed certificate and binds it to port 8443 for the server |
| [Unbind-Certificate.ps1](Unbind-Certificate.ps1) | **(admin)** Removes the certificate binding from port 8443 |
| [Launch-Server.ps1](Launch-Server.ps1) | Starts the server |
| [Launch-Client.ps1](Launch-Client.ps1) | Runs the .NET 10 client |
| [Launch-Client48.ps1](Launch-Client48.ps1) | Runs the .NET Framework 4.8 client |
| [Add-Firewall-Rule.ps1](Add-Firewall-Rule.ps1) | **(admin)** Adds a firewall rule that blocks all outbound traffic |
| [Remove-Firewall-Rule.ps1](Remove-Firewall-Rule.ps1) | **(admin)** Removes that firewall rule |
| [Remove-Registry.ps1](Remove-Registry.ps1) | **(admin)** Deletes two registry values that hold the certificate auto-update state, to force a fresh network request during validation |
| [Generate-Certificate.ps1](Generate-Certificate.ps1) | Optional. Creates a self-signed certificate and exports it as a `.crt` and a `.pfx` file |
| [Verify-Certificate.ps1](Verify-Certificate.ps1) | **(admin)** Optional. Verifies the exported certificate with `certutil` and prints the related CAPI2 events, without using a client |

## Background

### The system

The original system is a client/server product deployed on-premises. The client runs on Windows and accesses the server over HTTPS. The server is a third-party product with a self-signed certificate. Outbound Internet access from the environment is restricted.

### The symptom

When the system was deployed to a new production environment, HTTPS requests from the client to the server often timed out, even though the two machines were on the same LAN and ping replies took 1 ms.

### The cause

When the client validates the server certificate, Windows may, depending on the cache state of the machine, access the Internet to update its root certificates. Outbound traffic to the Internet was blocked (possibly by a firewall), so that access waited until it timed out. As a result, the HTTPS request to the server timed out as well.

## Environment

This repository was tested with:

- Windows 11 Pro 26H2
- PowerShell 5.1
- .NET 10.0, except [Client48](Client48/), which targets .NET Framework 4.8

The launch scripts call `dotnet run`, so you need the .NET SDK to build and run the projects.

Check the Windows version:

```powershell
Get-ComputerInfo | Select-Object OsName, OSDisplayVersion, OsHardwareAbstractionLayer
```

Check the PowerShell version:

```powershell
$PSVersionTable
```

Check the .NET version:

```powershell
dotnet --version
```

## Reproduce the behavior

> [!WARNING]
> These steps change your system. Step 1 binds a certificate to port 8443, Step 4 blocks all outbound traffic from the machine, and Step 5 deletes two registry values under `HKLM`. If you can, run them in a virtual machine, and clean up afterwards (Step 9).

### Step 1: Bind a self-signed certificate

Run [Bind-New-Certificate.ps1](Bind-New-Certificate.ps1) **as administrator**. It creates a self-signed certificate and binds it to port 8443, which is the port the server listens on.

### Step 2: Start the server

Run [Launch-Server.ps1](Launch-Server.ps1). The server prints:

```text
HTTPS Server running at https://localhost:8443/
Press Ctrl+C to stop.
```

### Step 3: Run a client in the normal case

On the same machine as the server, run a client. The two clients differ a little in how they behave on timeout, as described later.

- .NET 10: [Launch-Client.ps1](Launch-Client.ps1)
- .NET Framework 4.8: [Launch-Client48.ps1](Launch-Client48.ps1)

While Internet access is not blocked, the server prints a line for each request:

```text
Server received request at 2026-11-28T11:27:26.3025425+09:00 [GET] from [::1]:51507
Server received request at 2026-11-28T11:28:21.1362930+09:00 [GET] from [::1]:49729
```

The client prints:

```text
Client sending request at 2026-11-28T11:27:26.1471380+09:00
Client received response at 2026-11-28T11:27:26.3156396+09:00
<html><body><h1>Hello from the Simple Server!</h1></body></html>
Client elapsed time: 170.15 ms
```

The client received the response right after the request was sent. This is the baseline.

### Step 4: Block outbound traffic

Run [Add-Firewall-Rule.ps1](Add-Firewall-Rule.ps1) **as administrator**. It adds a Windows firewall rule that blocks all outbound traffic from the machine.

To check the rule:

1. Press `Windows Key + R`, type `wf.msc`, and press **Enter** to open Windows Defender Firewall with Advanced Security.
2. Click **Outbound Rules** in the left-hand column.
3. Find the rule named "CAPI2 Event52 Demo".

Then try to reach any website, for example `ping github.com`, to confirm that Internet access is blocked.

### Step 5: Clear the certificate cache state

Run [Remove-Registry.ps1](Remove-Registry.ps1) **as administrator**. It prints:

```text
Removed registry value: HKLM:\SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate\EncodedCtl
Removed registry value: HKLM:\SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate\LastSyncTime
```

### Step 6: Turn on the CAPI2 log

Turn on the CAPI2 event log. It is off by default. In Event Viewer, open *Applications and Services Logs → Microsoft → Windows → CAPI2 → Operational*, right-click it and choose **Enable Log**.

Alternatively, run this command as administrator:

```powershell
wevtutil sl Microsoft-Windows-CAPI2/Operational /e:true
```

### Step 7: Run the clients again

The two clients behave differently here.

The .NET 10 client times out after 5 seconds, because the HTTP request timeout is set to 5 seconds in the client source code:

```powershell
PS > .\Launch-Client.ps1
Client sending request at 2026-11-28T22:17:06.6361344+09:00
Client received exception at 2026-11-28T22:17:11.6584373+09:00: TaskCanceledException: The request was canceled due to the configured HttpClient.Timeout of 5 seconds elapsing.
Client elapsed time: 5023.06 ms
```

The .NET Framework 4.8 client times out after more than 10 seconds, even though the timeout is also set to 5 seconds in its source code:

```powershell
PS > .\Launch-Client48.ps1
Client sending request at 2026-11-28T22:18:07.9959329+09:00
Client received exception at 2026-11-28T22:18:19.3164587+09:00: TaskCanceledException: A task was canceled.
Client elapsed time: 11319.91 ms
```

### Step 8: Inspect the CAPI2 log

In Event Viewer, open the CAPI2 log and look for Event ID 52 ("Retrieve Object from Network") followed by Event ID 53. These events are the attempt that Windows made to retrieve an object from the network.

### Step 9: Clean up

1. Run [Remove-Firewall-Rule.ps1](Remove-Firewall-Rule.ps1) **as administrator**. A machine restart may be needed before Internet access fully recovers.
2. Run [Unbind-Certificate.ps1](Unbind-Certificate.ps1) **as administrator** to remove the certificate binding from port 8443. The certificate itself stays in the Windows certificate store; remove it manually if you want to.
3. If you no longer need the CAPI2 log, turn it off again:

   ```powershell
   wevtutil sl Microsoft-Windows-CAPI2/Operational /e:false
   ```

4. If you changed any Group Policy setting described below, set it back as well.

## Optional: trigger the events without a client

You can also trigger the same network retrieval without running a client, by verifying a certificate with `certutil`.

1. Run [Generate-Certificate.ps1](Generate-Certificate.ps1). It creates a self-signed certificate and exports it as `CAPI2 Event52 Demo.crt` and `CAPI2 Event52 Demo.pfx`.
2. With Steps 4 and 5 applied, run [Verify-Certificate.ps1](Verify-Certificate.ps1) **as administrator**. The script turns on the CAPI2 log, verifies the `.crt` file with `certutil -verify`, and then prints the events with ID 20, 52 and 53 recorded in the last 20 seconds. Event ID 20 marks the completion of retrieving a third-party root certificate from the network. When the script ends, it restores the log to its previous setting, so Step 6 is not needed for it.

> [!NOTE]
> The exported `.pfx` file uses the fixed password `password123`. It is for this demo only. Delete the exported files when you are done.

## Understanding the results

| Client | Configured timeout | Observed |
| --- | --- | --- |
| .NET 10 | 5 s | 5,023.06 ms |
| .NET Framework 4.8 | 5 s | 11,319.91 ms |

Both clients run into the same problem: the HTTPS request cannot finish while Windows waits for the certificate retrieval to time out. They differ only in when they give up.

Both clients accept any server certificate: the certificate validation callback in each of them always returns `true`. So the delay does not come from a rejected certificate. It suggests that the wait happens while Windows builds the certificate chain, before the callback is able to decide anything.

The .NET Framework 4.8 client enables verbose network tracing (see [App.config](Client48/App.config)) and writes it to `network.log` in the same directory as `Client48.exe`, so you can see where the time goes.

We have not found official documentation that explains why the application-level timeout is not honored on .NET Framework 4.8 here. One plausible explanation, which is a hypothesis and has not been verified, is that building the certificate chain is a synchronous native call that the timeout cannot interrupt, so the timeout can only take effect after the call returns. A [discussion in the .NET runtime repository](https://github.com/dotnet/runtime/issues/35839) describes a related limitation for .NET Core: building a certificate chain cannot be canceled with a cancellation token.

## Configure the Windows behavior

The way Windows retrieves certificates can be configured with Group Policy.

### Turn off automatic root certificate updates

Find this Group Policy path:

```text
Computer Configuration →
Administrative Templates →
System →
Internet Communication Management →
Internet Communication Settings
```

Set the policy *Turn off Automatic Root Certificates Update* to **Enabled**. This stops that particular update mechanism, but it does not disable all network retrieval during chain building. With this policy enabled, the client no longer times out in this demo.

> [!CAUTION]
> This changes the certificate behavior of the whole machine: the machine no longer refreshes its root certificates through this mechanism. Evaluate the security implications before using it outside a test machine.

### Network retrieval settings (documented, not tested here)

Find this Group Policy path:

```text
Computer Configuration →
Windows Settings →
Security Settings →
Public Key Policies →
Certificate Path Validation Settings →
Network Retrieval
```

Microsoft documents two settings here that relate to network retrieval during path validation:

- **Default URL retrieval timeout (in seconds):** the timeout for network retrieval during path validation. See [Manage Network Retrieval and Path Validation](https://technet.microsoft.com/en-us/library/cc771429).
- **Allow issuer certificate (AIA) retrieval:** a checkbox rather than a standalone On/Off policy. Select *Define these policy settings*, then clear *Allow issuer certificate* to prevent downloading missing intermediate certificates through AIA. This is a different mechanism from the automatic root certificate update shown in this repository.

This repository has not tested the effect of these two settings on the behavior shown here.

## Tracing

- **CAPI2 log:** the CAPI2 event log in Event Viewer records the certificate retrieval attempts (see Step 6 and Step 8).
- **`network.log`:** the .NET Framework 4.8 client writes a verbose network trace to this file, next to `Client48.exe`.

## References

- [SslStream should support cancelling certificate chain building (dotnet/runtime #35839)](https://github.com/dotnet/runtime/issues/35839)
- [Manage Network Retrieval and Path Validation (Microsoft)](https://technet.microsoft.com/en-us/library/cc771429)
