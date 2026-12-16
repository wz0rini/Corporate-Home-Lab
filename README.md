# On-Premises Corporate Network & SOC Home Lab

## Project Overview
This project documents the design, deployment, and monitoring of a segmented on-premises corporate network running locally on VMware Workstation Pro. The environment simulates a small enterprise infrastructure with a stateful firewall (OPNsense), Windows Active Directory (`lab.pwr.com`), Group Policy hardening, PowerShell user onboarding, and a centralized SIEM (Splunk) for endpoint telemetry and attack detection.

The goal of this lab is to practice core networking, Windows system administration, and blue-team detection skills in a controlled, isolated environment.

---

## Network Topology & Addressing

The lab uses isolated VMware Host-Only virtual networks (broadcast domains) routed and filtered through OPNsense. VMware's built-in DHCP is disabled on internal switches.

| Network Zone | VMware Switch | Subnet | Gateway | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **WAN** | `VMnet8` (NAT) | DHCP (Host NAT) | NAT Gateway | Outbound internet access for updates |
| **LAB-LAN** | `VMnet2` (Host-Only) | `10.10.10.0/24` | `10.10.10.1` | Client workstations |
| **LAB-SERVERS** | `VMnet3` (Host-Only) | `10.10.20.0/24` | `10.10.20.1` | Core servers (AD DC, SIEM) |

### Host Inventory

| Hostname        | Role                    | Operating System        | IP Address                      | vCPU / RAM / Disk      |
| :-------------- | :---------------------- | :---------------------- | :------------------------------ | :--------------------- |
| `opnsense-fw`   | Firewall & Router       | OPNsense (FreeBSD)      | `10.10.10.1` / `10.10.20.1`     | 2 vCPU / 2 GB / 20 GB  |
| `DC-01`         | Domain Controller & DNS | Windows Server 2022     | `10.10.20.10/24`                | 2 vCPU / 4 GB / 60 GB  |
| `WS-01`         | Corporate Workstation   | Windows 11              | `DHCP (LAB-LAN, 10.10.10.0/24)` | 2 vCPU / 4 GB / 60 GB  |
| `splunk-server` | Centralized SIEM        | Ubuntu Server 24.04 LTS | `10.10.20.20/24`                | 4 vCPU / 6 GB / 100 GB |

**Host Hardware:** AMD Ryzen 5 3600 (6C/12T), 32 GB DDR4 RAM, VMware Workstation Pro 26H1.

---

## Skills & Technologies Demonstrated (Implemented)
* **Networking & Firewalling:** OPNsense triple-NIC setup, inter-subnet segmentation, port aliases, egress filtering, isolation from the physical home network.
* **Identity & Access Management:** Active Directory Domain Services (AD DS), internal DNS (Forward & Reverse Lookup Zones), custom OU hierarchy, least-privilege workstation administration (`adm-` convention).
* **Policy & Automation:** Group Policy Objects (GPO), bulk user onboarding from CSV using PowerShell.
* **Linux Administration:** Ubuntu Server 24.04 deployment, Netplan static networking, LVM logical volume expansion, SSH management.

---

## Project Roadmap

### Phase 1: Network Segmentation & Active Directory (Completed)
* [x] Deploy OPNsense (`opnsense-fw`) with WAN, `LAB-LAN`, and `LAB-SERVERS` interfaces.
* [x] Deploy `DC-01`, promote to Domain Controller for `lab.pwr.com`, and configure Forward/Reverse DNS.
* [x] Join `WS-01` to `lab.pwr.com` across subnets.
* [x] Build OU structure (`Corp_Objects`), separate admin accounts, and hardening GPOs.
* [x] Automate user creation with a PowerShell script (`OnboardUsers.ps1`).
* [x] Restrict `LAB-LAN` to `LAB-SERVERS` traffic using OPNsense port aliases and block access to the physical home network.

### Phase 2: SIEM Deployment & Telemetry (In Progress)
* [x] Deploy `splunk-server` (Ubuntu 24.04 LTS) with static IP `10.10.20.20` and 100 GB LVM root volume.
* [x] Finalize OPNsense egress filtering on `LAB-SERVERS` and allow Universal Forwarder traffic (`9997/TCP`).
* [ ] Install Splunk Enterprise under a dedicated `splunk` service account.
* [ ] Enable Windows Advanced Audit Policies and PowerShell logging via GPO.
* [ ] Deploy Sysmon and Splunk Universal Forwarders to `DC-01` and `WS-01`.

### Phase 3: Detection Engineering & Operations (Planned)
* [ ] Simulate 4–5 adversary techniques with Atomic Red Team (MITRE ATT&CK mapped).
* [ ] Document SPL detection queries, screenshots, and false-positive notes.
* [ ] Write one structured Incident Response report based on a simulated attack.
* [ ] Add operational runbooks (`runbooks/`) for helpdesk and NOC troubleshooting.

### Future Work (Out of Current Scope)
* Suricata IDS/IPS integration on OPNsense.
* Syslog forwarding from OPNsense to the SIEM.
* Configuration automation with Ansible.

---

## Repository Structure
* `01-Network-OPNsense/` — OPNsense interface setup, firewall rules, isolation tests, and `WS-01` setup.
* `02-Active-Directory/` — `DC-01` deployment, DNS setup, OU hierarchy, GPOs, and PowerShell onboarding script.
* `03-SIEM-Monitoring/` — Ubuntu SIEM server setup, LVM configuration, and Splunk deployment (`in progress`).

---

## Known Limitations & Design Compromises
* **IPv6 on `DC-01`:** IPv6 was disabled on the Domain Controller network adapter to simplify IPv4-only lab troubleshooting. In production environments, Microsoft recommends keeping IPv6 enabled and preferring IPv4 via prefix policies instead.
* **Splunk Licensing:** Splunk runs on a 60-day Enterprise Trial (500 MB/day). After 60 days, it converts to Splunk Free, which retains log ingestion and SPL search but disables automated alerting and authentication. Detection queries and dashboards are documented via screenshots and exported SPL.