# Identity Infrastructure: Active Directory Forest Promotion & Domain Controller Deployment (DC-01)

This document describes the `DC-01` setup: the VM settings, static IP address, Active Directory (AD DS) installation, DNS configuration, and joining `WS-01` to the domain. 

---

## 🖥️ VM Settings

![DC-01 Hardware Allocation Mapping](assets/dc01_hardware_mapping.png)

- **Operating System:** Windows Server 2022 Standard (Desktop Experience).
- **Resources:** 4 GB RAM, 2 CPU cores, 60 GB disk (NVMe)
- **Network Adapter:** Custom (`VMnet3`), a host-only network (LAB-SERVERS, `10.10.20.0/24`)

> [!IMPORTANT]
> **Network Interface Mapping:** The adapter is connected to `VMnet3` only. Traffic between `WS-01` (LAB-LAN) and `DC-01` therefore passes through the OPNsense firewall rules.

![Windows Server 2022 OS Selection](assets/dc01_os_selection.png)

---

## 🌐 Static IP address

A domain controller needs a fixed address, so I set a static IP on `Ethernet0` before installing AD DS. The output of `ipconfig /all`:

* **Host name:** `DC-01`
* **IPv4 address:** `10.10.20.10`
* **Subnet mask:** `255.255.255.0` (/24)
* **Default gateway:** `10.10.20.1` (OPNsense interface on `VMnet3`)
* **DNS server:** `127.0.0.1` (the server uses its own DNS service)

![DC-01 Network Adapter Verification](assets/dc01_static_ip_verify.png)

---

## 🌲 Installing Active Directory (AD DS)

### 1. New Forest

I ran the AD DS Configuration Wizard and created a new forest:

* **Operation:** Add a new forest
* **Root domain name:** `lab.pwr.com`


![New Forest Configuration](assets/dc01_new_forest.png)

### 2. Domain Controller Options

* **Forest and domain functional level:** Windows Server 2016
* **DNS server:** installed together with AD DS
* **Global Catalog:** enabled (the first domain controller in a forest must be a Global Catalog)
* **DSRM password:** set (used for directory recovery; stored outside the repository)

![Domain Controller Options Configuration](assets/dc01_domain_options.png)

### 3. Prerequisites Check

* **Cryptography warning:** about weaker NT 4.0-compatible algorithms. I ignored it because the lab has no legacy systems.
* **DNS delegation warning:** the wizard could not create a delegation because there is no parent DNS zone above `lab.pwr.com`. This is expected in an isolated lab.

![AD DS Prerequisites Checks Passed](assets/dc01_prerequisites_passed.png)

---

## 🌐 DNS Configuration

After the promotion and reboot I changed three things:

1. **IPv6:** unchecked `TCP/IPv6` on the adapter to simplify IPv4-only troubleshooting (see "Known Limitations" in the README).
2. **Reverse lookup zone:** created `20.10.10.in-addr.arpa` (for `10.10.20.0/24`) in DNS Manager (`dnsmgmt.msc`) and ran `ipconfig /registerdns` to create the PTR record for `DC-01.lab.pwr.com`.
3. **Forwarder:** removed the secondary DNS servers from the adapter and set `10.10.20.1` (OPNsense) under DNS Manager → Forwarders. `DC-01` resolves internal names itself and forwards external names (e.g. `google.com`) to OPNsense.

---

## 💻 Joining WS-01 To The Domain

`WS-01` is on `VMnet2` (`10.10.10.0/24`), a different subnet than `DC-01`, so the join goes through the firewall.

### Current Network Settings On WS-01

* **IP address:** assigned by DHCP from OPNsense (LAB-LAN, `10.10.10.0/24`)
* **Gateway:** `10.10.10.1` (OPNsense LAN interface)
* **DNS servers:** `10.10.20.10` (`DC-01`) and `10.10.10.1` (OPNsense), both provided by the OPNsense DHCP server

The workstation must use `DC-01` as a DNS server, otherwise it cannot find the domain.

### Steps

1. Opened System Properties (`sysdm.cpl`) on `WS-01`.
2. Changed membership to the domain `lab.pwr.com`.
3. Signed in with the domain administrator account (`LAB\Administrator`).
4. Confirmed the "Welcome to the domain" message.

![WS-01 Domain Join Success](assets/ws01_domain_joined.png)

---

## 📌 Environment Snapshot Baselines

I took VMware snapshots before adding the strict OPNsense firewall rules:

* **`DC-01`:** `01-AD-Promoted-DNS-Healthy` (AD DS installed, reverse DNS working, forwarder set)
* **`WS-01`:** `01-Domain-Joined-LAB-Admin` (joined to `lab.pwr.com`, domain logon tested)
