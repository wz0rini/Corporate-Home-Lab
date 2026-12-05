# Virtual Network Infrastructure Configuration

This document describes the virtual network setup for the isolated lab in VMware Workstation Pro. It also covers the OPNsense configuration and some network connectivity tests.

## 🌐 Virtual Network Editor Configurations

To control traffic with the firewall and simulate enterprise routing, three separate virtual networks (VMnets, each its own broadcast domain) are configured in VMware's Virtual Network Editor.

![VMware Virtual Network Editor Setup](assets/vnet_config.png)

> [!NOTE]
> `VMnet2` and `VMnet3` are host-only networks with the option "Connect a host virtual adapter to this network" turned off, so the Windows host has no interface in them. For this reason the Virtual Network Editor lists their type as "Custom". VMs in one of these networks can reach VMs in the other only through OPNsense.
### 1. WAN Interface (External Gateway)
* **VMware Switch:** `VMnet8`
* **Network Type:** NAT (Network Address Translation)
* **DHCP State:** Enabled (Managed natively by VMware host to provide dynamic outbound internet access)
* **Purpose:** Gives OPNsense outbound internet access for updates. 

### 2. LAB-LAN Subnet (Workstation Zone)
* **VMware Switch:** `VMnet2`
* **Network Type:** Host-Only (No direct connection to the physical home network)
* **DHCP State:** **Disabled** (Turned off at the hypervisor level to allow internal OPNsense/Active Directory management)
* **Subnet Scope:** `10.10.10.0/24`
* **Purpose:** Houses corporate client devices and endpoint systems (e.g., Windows 11 Workstations).

### 3. LAB-SERVERS Subnet (Infrastructure Zone)
* **VMware Switch:** `VMnet3`
* **Network Type:** Host-Only (No direct connection to the physical home network)
* **DHCP State:** **Disabled** (Turned off at the hypervisor level)
* **Subnet Scope:** `10.10.20.0/24`
* **Purpose:** Hosts the domain controller and the SIEM server.

### Hypervisor Hardware Mapping
![OPNsense Virtual Hardware Allocation](assets/opnsense_hardware.png)

### Final Firewall Console Verification
![OPNsense Final Console Routing](assets/opnsense_final_console.png)

## ⚙️ OPNsense Setup Wizard

After the console installation, the setup was finished in the OPNsense web wizard, opened from `WS-01`.
### Key Setup Parameters: 
* **Hostname:** `opnsense-fw`
* **Domain:** `lab.pwr.com` (Matches the Active Directory domain name, so DHCP clients get the correct domain name via Option 15)
* **DNS Servers:** `1.1.1.1` (Cloudflare) / `9.9.9.9` (Quad9)
* **Timezone:** `Europe/Warsaw` (Same timezone on all hosts makes log correlation easier)
### WAN Private IP Bypass Policy 
Because the OPNsense WAN interface is nested behind VMware NAT (`192.168.67.0/24`), default blocking policies had to be explicitly disabled to allow outbound internet translation: 

![OPNsense WAN Interface Bypass Configuration](assets/opnsense_wan_bypass.png)

* **Block RFC1918 Private Networks:** **Disabled** (Unchecked)
* **Block Bogon Networks:** **Disabled** (Unchecked)
### Completed System Dashboard 
After applying the settings and setting the root password, OPNsense reloaded and the dashboard became available.

![Active OPNsense System Dashboard](assets/opnsense_dashboard_active.png)

---

## 🔒 OPNsense Inter-Subnet Firewall Rules
To enforce least-privilege network isolation between user endpoints (`LAB-LAN`: `10.10.10.0/24`) and critical server infrastructure (`LAB-SERVERS`: `10.10.20.0/24`), stateful firewall rules and port aliases were deployed on OPNsense.
### 1. Port Aliases
**AD Core Ports:**

| Port          | Service / Protocol                 | Functional Purpose               |
| :------------ | :--------------------------------- | :------------------------------- |
| **53**        | DNS (TCP/UDP)                      | Domain Name Resolution           |
| **88**        | Kerberos (TCP/UDP)                 | User Authentication              |
| **123**       | NTP (UDP)                          | Domain Time Synchronization      |
| **135**       | RPC (TCP)                          | Endpoint Mapper / DCOM           |
| **389 / 636** | LDAP / LDAPS                       | Directory Queries & Security     |
| **445**       | SMB (TCP)                          | Group Policy Processing & SYSVOL |
| **3268**      | Global Catalog                     | Multi-Domain Forest Searches     |
| **464**       | Kerberos Password Change (TCP/UDP) | Password Changes & `kpasswd`     |

**Splunk Ports:**

| **Port** | **Service / Protocol**        | **Functional Purpose**            |
| -------- | ----------------------------- | --------------------------------- |
| **8000** | HTTP / HTTPS (TCP)            | Splunk Web Interface & Management |
| **9997** | Splunk S2S / Forwarding (TCP) | Universal Forwarder Log Ingestion |
### 2. Host & Network Aliases
* **`Host_DC01`:** `10.10.20.10` (`DC-01` - Active Directory Domain Controller) 
* **`Host_SIEM`:** `10.10.20.20` (`splunk-server` - Splunk Enterprise SIEM) 
* **`Home_Networks`:** `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` (RFC1918 private address ranges)
### 3. `LAB-LAN` Interface Rule Base Order

| Priority | **Protocol** | Action  | Source        | Destination       | Ports           | Description                                                |
| :------- | :----------- | :------ | :------------ | :---------------- | :-------------- | :--------------------------------------------------------- |
| **1**    | IPv4 TCP/UDP | `Pass`  | `LAB_LAN net` | `Host_DC01`       | `AD_Core_Ports` | Permits AD & DNS traffic strictly to `DC-01`               |
| **2**    | IPv4 TCP     | `Pass`  | `LAB_LAN net` | `Host_SIEM`       | `Splunk_Ports`  | Permits Splunk Web UI (`8000`) and log forwarding (`9997`) |
| **3**    | IPv4+6 \*    | `Block` | `LAB_LAN net` | `LAB_SERVERS net` | `ANY`           | Denies all other lateral traffic to the server subnet      |
| **4**    | IPv4+6 \*    | `Block` | `LAB_LAN net` | `Home_Networks`   | `ANY`           | Isolates the lab from home and private RFC1918 networks    |
| **5**    | IPv4 \*      | `Pass`  | `LAB_LAN net` | `ANY`             | `ANY`           | Allows IPv4 outbound internet access via WAN (`VMnet8`)    |
| **6**    | IPv6 \*      | `Pass`  | `LAB_LAN net` | `ANY`             | `ANY`           | Allows IPv6 outbound internet access via WAN (`VMnet8`)    |

![Firewall Rule Configuration](assets/opnsense_rules.png)
### 4. Isolation Verification
![Network Lockdown Connection Test](assets/opnsense_test_results.png)

---
## 💡 Troubleshooting / Lessons Learned

**No internet access on the SIEM server**
- Problem: Ubuntu could not reach the internet.
- Cause: no firewall rule on the OPT1 interface.
- Fix: added a temporary allow rule (to be replaced with egress filtering).
