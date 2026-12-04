# Identity Governance: Active Directory OU Architecture & GPOs

This document describes the Organizational Unit (OU) layout, administrative delegation, automated user onboarding script, and Group Policy Objects (GPOs) in `lab.pwr.com`.

---

## 📁 Organizational Unit (OU) Architecture

To apply Group Policy Objects cleanly and separate administrative accounts from standard users, a custom OU hierarchy was created under `lab.pwr.com` instead of using the default `Users` and `Computers` containers:

* **`Corp_Objects`** (Top-Level Root OU)
  * **`Workstations`** - Domain-joined client endpoints (e.g., `WS-01`).
  * **`Groups`** - Security groups for access delegation (e.g., `Sec-Workstation-Admins`).
  * **`Users`** - Parent container for corporate user accounts:
    * **`Standard_Users`** - Standard employee accounts.
    * **`Workstation_Admins`** - Dedicated accounts for workstation administrators.

![Active Directory OU Structure](assets/ad_ou_structure.png)

---

## 👤 Workstation Administrator Account

To avoid using the built-in `Domain Administrator` account for daily endpoint tasks, a dedicated workstation admin account was created:

| Identity Attribute                   | Provisioned Parameter                                                 |
| :----------------------------------- | :-------------------------------------------------------------------- |
| **Full Name**                        | John Doe                                                              |
| **User Logon Name (sAMAccountName)** | `adm-jdoe`                                                            |
| **User Principal Name (UPN)**        | `adm-jdoe@lab.pwr.com`                                                |
| **Assigned Role**                    | Workstation & Endpoint Administrator                                  |
| **Distinguished Name (DN)**          | `OU=Workstation_Admins,OU=Users,OU=Corp_Objects,DC=lab,DC=pwr,DC=com` |

---

## ⚡ Automated User Onboarding via Custom PowerShell Script

To standardize user creation and avoid manual typos, a PowerShell script (`02-Active-Directory/scripts/OnboardUsers.ps1`) imports employee records from a CSV file into `Standard_Users`. The script prompts securely for a temporary password (`Read-Host -AsSecureString`) rather than hardcoding credentials and forces a password reset at first logon.

### 1. Input Dataset (`C:\LabSetup\users.csv`)

```csv
FirstName,LastName,Username,Department,JobTitle
Alice,Smith,asmith,Finance,Financial Analyst
Bob,Jones,bjones,IT,Helpdesk Technician
Charlie,Brown,cbrown,HR,HR Coordinator
Diana,Prince,dprince,Security,SOC Analyst
```

### 2. Execution Verification

Running the script created all four user accounts in `Standard_Users`:

![PowerShell Console Output](assets/ad_ps_execution.png)

![Populated Standard Users OU](assets/ad_bulk_users.png)

---

## 🛡️ Local Admin Delegation via GPO

Instead of adding individual admin accounts to each workstation, local administrator rights are delegated through a security group and Group Policy Preferences (GPP).

### 1. Administrative Security Group Architecture

| Group Name                   | Scope  | Target OU             | Assigned Members | Purpose                                                               |
| :--------------------------- | :----- | :-------------------- | :--------------- | :-------------------------------------------------------------------- |
| **`Sec-Workstation-Admins`** | Global | `Corp_Objects/Groups` | `adm-jdoe`       | Grants workstation admins local administrator rights on workstations. |

### 2. Group Policy Object (GPO) Deployment

* **Policy Name:** `GPO_Workstation_Admins`
* **Target OU Link:** `OU=Workstations,OU=Corp_Objects,DC=lab,DC=pwr,DC=com`
* **Path:** `Computer Configuration` -> `Preferences` -> `Control Panel Settings` -> `Local Users and Groups`
* **Enforced Action:** Update target group `Administrators (built-in)` to add domain security group `LAB\Sec-Workstation-Admins`.

### 3. Policy Verification

![Security Group Configuration](assets/gpo_sec_group.png)

![GPO Local Admin Preference](assets/gpo_local_admin.png)

![Local administrative rights check](assets/ad_local_admin_verify.png)

---

## 🔒 Security Baselines & Account Lockout Policy

### 1. Domain-Wide Account Lockout (`Default Domain Policy`)

Account lockout settings were configured in **`Default Domain Policy`** (linked to `lab.pwr.com`) rather than a workstation OU GPO so that the policy applies to all domain user accounts across Active Directory:

- **Path:** `Computer Configuration` -> `Policies` -> `Windows Settings` -> `Security Settings` -> `Account Policies` -> `Account Lockout Policy`
- **Account lockout threshold:** `5` invalid logon attempts
- **Account lockout duration:** `15` minutes
- **Reset account lockout counter after:** `15` minutes

![Account lockout policy settings](assets/ad_default_domain_account_lockout_policy.png)

![Lockout policy verified with Get-ADDefaultDomainPasswordPolicy](assets/ad_lockout_policy_verify.png)

### 2. Workstation Hardening (`GPO_Workstation_Hardening`)

Linked to `OU=Workstations,OU=Corp_Objects,DC=lab,DC=pwr,DC=com` to enforce endpoint security baselines:

| Setting Area           | Policy Path                       | Configured Value                                                                                           |
| :--------------------- | :-------------------------------- | :--------------------------------------------------------------------------------------------------------- |
| **Logon Banner Title** | `Local Policies/Security Options` | `WARNING: RESTRICTED SYSTEM`                                                                               |
| **Logon Banner Text**  | `Local Policies/Security Options` | `Authorized access only. All activity is logged and monitored.`                                            |
| **Host Firewall**      | `Windows Defender Firewall`       | **Domain profile firewall ON;** Inbound RDP (TCP/UDP 3389) allowed only from `10.10.20.0/24` (LAB-SERVERS) |

### 3. Policy Enforcement & User Provisioning Verification 

- **First-Logon Password Reset:** Signed in as `LAB\asmith` on `WS-01` using the temporary password; Windows immediately required a password change before loading the desktop.
- **Account Lockout & Event ID `4740`:** Tested `LAB\asmith` on `WS-01` with 5 invalid passwords. The 6th sign-in attempt was rejected even with the valid password, and `DC-01` logged **Event ID `4740`** identifying `asmith` as the locked account and `WS-01` as the source computer.

 ![Interactive Logon Legal Banner](assets/ad_interactive_banner.png) 
 
 ![Standard User First-Logon Password Prompt](assets/ad_user_first_logon.png)

![Account lockout screen on WS-01](assets/ad_account_lockout_verify.png)

![Event ID 4740 on DC-01](assets/ad_event_4740.png)

---

## 💡 Troubleshooting / Lessons Learned

**Onboarding script reported `[SUCCESS]` on a failed password**

- **Problem:** Entering a weak temporary password triggered a password complexity error, yet the script still printed `[SUCCESS]`.
- **Cause:** `New-ADUser` creates the user object before setting the password, and the password error was non-terminating by default.
- **Fix:** Added `-ErrorAction Stop` and a `try/catch` block to catch failures accurately and warn that a disabled leftover account must be removed before re-running.

**Account lockout policy did not belong in the Workstations GPO**

- **Problem:** I first configured account lockout in the GPO linked to the `Workstations` OU.
- **Cause:** account policies for domain accounts only take effect from a GPO linked at the domain level (or a fine-grained password policy). In an OU-linked GPO they only affect local accounts on the computers.
- **Fix:** moved the lockout settings to `Default Domain Policy` and tested with `asmith` (Event ID 4740).