# Endpoint Deployment: Windows 11 Workstation (WS-01)

This document describes the setup of `WS-01`, the first client machine in the lab. Before the domain controller was ready, it was used to open the OPNsense web interface from inside the internal network.

## 🖥️ VM Settings

![Windows 11 VM settings](assets/ws01_hardware_mapping.png)

* **VM location:** `C:\VMware_VMs\WS-01\` (NVMe disk)
* **Encryption:** only the files needed for the virtual TPM 2.0 module are encrypted (Windows 11 requires a TPM). The disk itself is not encrypted, so the impact on disk speed is minimal.
* **Resources:** 4 GB RAM, 2 CPU cores, 60 GB disk
* **Network adapter:** Custom: `VMnet2` (LAB-LAN, `10.10.10.0/24`)

> [!IMPORTANT]
> The adapter is connected to `VMnet2` only, so all traffic from `WS-01` goes through the OPNsense firewall.

## 🛠️ Installing Windows 11 without internet access

`VMnet2` is a host-only network with no direct internet access, and Windows 11 setup normally requires a connection. To create a local account instead, I pressed `Shift + F10` at the region screen to open a command prompt and ran:

```cmd
OOBE\BYPASSNRO
```

This enables the "I don't have internet" option, so setup can continue with a local account.

![Windows 11 setup bypass](assets/ws01_bypass_cmd.png)

## 🌐 Network verification

After creating the local account, I checked the network settings with `ipconfig`:

* **IP address:** `10.10.10.102` (Example lease from the OPNsense DHCP server; the address can change)
* **Subnet mask:** `255.255.255.0` (/24)
* **Default gateway:** `10.10.10.1` (OPNsense LAN interface)

![ipconfig output on WS-01](assets/ws01_ipconfig_verify.png)

### Connectivity tests

I ran three ping tests from `WS-01`:

1. `ping 10.10.10.1`: the gateway (OPNsense) is reachable.
2. `ping 1.1.1.1`: traffic reaches the internet, so NAT works.
3. `ping google.com`: names are resolved by the OPNsense DNS resolver (Unbound).

![Ping tests](assets/ws01_internet_proof.png)