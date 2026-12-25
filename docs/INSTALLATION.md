# Installation guide

Step-by-step instructions to rebuild this lab from scratch. This is the "how," written for someone replicating it — for the "why" and what went wrong along the way, see [`write-up.pdf`](write-up.pdf).

## Prerequisites

- A hypervisor: VMware Workstation or VirtualBox
- A host with at least 24 GB RAM free for the VMs (see sizing table below)
- ISOs: Ubuntu Server 24.04/26.04 LTS, Windows Server (2019/2022), Windows 10 Pro (optional)
- Internet access on the host for downloads

## 1. Network design

Every VM gets **two adapters**: NAT (internet) and Host-only (lab traffic, isolated from your home network).

Create a host-only network at `192.168.56.0/24` (VMware: Virtual Network Editor → VMnet1, Host-only, DHCP off, your host gets `192.168.56.1`).

| Machine | Role | Lab IP | Suggested RAM |
| --- | --- | --- | --- |
| DC01 | Windows Server, domain controller | 192.168.56.20 | 4 GB |
| WS01 | Windows 10 workstation (optional) | 192.168.56.30 | 4 GB |
| SIEM | Ubuntu Server, Elastic Stack | 192.168.56.10 | 8–10 GB |
| SOAR | Ubuntu Server, Shuffle + MISP (Docker) | 192.168.56.40 | 8–10 GB |
| Caldera | Ubuntu Server, attacker | 192.168.56.100 | 3–4 GB |

## 2. Domain controller (DC01)

In an admin PowerShell, identify and rename your adapters, then set a static IP on the lab adapter:

```powershell
Get-NetAdapter
Rename-NetAdapter -Name "<nat-adapter>" -NewName "NAT"
Rename-NetAdapter -Name "<lab-adapter>" -NewName "LAB"
New-NetIPAddress -InterfaceAlias "LAB" -IPAddress 192.168.56.20 -PrefixLength 24
Rename-Computer -NewName DC01 -Restart
```

After the reboot, promote it to a domain controller (pick your own domain name):

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSForest -DomainName "corp.lab" -InstallDns
```

You'll be asked for a Safe Mode Administrator password — set one and confirm. The server reboots on its own when done.

After the second reboot, fix DNS so it doesn't leak the NAT adapter's address:

```powershell
Add-DnsServerForwarder -IPAddress <your-NAT-gateway-ip>
Set-DnsClient -InterfaceAlias "NAT" -RegisterThisConnectionsAddress $false
```

## 3. Windows 10 workstation (optional)

Rename adapters the same way, set a static IP (`192.168.56.30`), point DNS at the domain controller, then join the domain:

```powershell
Set-DnsClientServerAddress -InterfaceAlias "LAB","NAT" -ServerAddresses 192.168.56.20
Add-Computer -DomainName corp.lab -Credential CORP\Administrator -Restart
```

Verify with `Test-ComputerSecureChannel` (should return `True`).

## 4. Windows telemetry (no Sysmon)

On **every** monitored Windows host, run [`windows/enable-audit-policy.ps1`](../windows/enable-audit-policy.ps1) as Administrator. It turns on:

- Process creation, logon, account and group management auditing
- Full command-line logging in event 4688
- PowerShell script block logging

## 5. SIEM: Elasticsearch, Kibana, Fleet

On the Ubuntu SIEM VM, set a static IP via netplan (`/etc/netplan/60-lab.yaml`, address `192.168.56.10/24`), then run [`scripts/install-elk.sh`](../scripts/install-elk.sh) (edit the IP inside it first).

**Save the `elastic` password printed during install.** Then open `http://192.168.56.10:5601`, complete the enrollment with the token and verification code the script's output describes, and log in.

### Set up Fleet

1. **Fleet → Settings → Outputs**: confirm the host is `https://192.168.56.10:9200` and the CA fingerprint is set (get it with `sudo openssl x509 -fingerprint -sha256 -noout -in /etc/elasticsearch/certs/http_ca.crt`).
2. **Fleet → Agents → Add Fleet Server → Quick Start**, URL `https://192.168.56.10:8220`. Run the generated commands on the SIEM itself.
3. Create an agent policy (e.g. `Windows`) with the **System** and **Windows** integrations.
4. **Add agent** for each Windows host, choosing the Windows tab, and append `--insecure` to the install command (self-signed lab certificate).

Verify: **Fleet → Agents** shows each host as **Healthy**, and Kibana **Discover** returns results for `host.name : "<your-host>"`.

## 6. Threat intel and SOAR: MISP + Shuffle

On a second Ubuntu VM (static IP `192.168.56.40`), install Docker, then:

```bash
git clone https://github.com/Shuffle/Shuffle && cd Shuffle
mkdir -p shuffle-database && sudo chown -R 1000:1000 shuffle-database
echo "vm.max_map_count=262144" | sudo tee /etc/sysctl.d/99-shuffle.conf && sudo sysctl --system
sudo docker compose up -d
```

Open `https://<soar-ip>:3443` and create the admin account on first visit.

```bash
cd ~ && git clone https://github.com/MISP/misp-docker && cd misp-docker
cp template.env .env
# edit .env: set BASE_URL=https://<soar-ip>
sudo docker compose pull && sudo docker compose up -d
```

Open `https://<soar-ip>` and log in (default `admin@admin.test` / `admin` unless set in `.env`) — change the password immediately.

Create a MISP event with at least one indicator (e.g. a `filename` attribute matching your Caldera agent's binary name), and **Publish** it.

## 7. Detection rule

In Kibana, create an Elasticsearch query rule following [`detections/caldera-activity-dc01.md`](../detections/caldera-activity-dc01.md). Key points:
- Group by `process.command_line`, action frequency **"On status changes"** (not "on check intervals" — the latter re-fires for every check while a match is still inside the lookback window)
- Action: a webhook connector pointed at a Shuffle webhook trigger

## 8. SOAR workflow

In Shuffle, build a workflow: **Webhook → Http → Shuffle Tools (Execute python)**, following [`shuffle/workflow-redacted.json`](../shuffle/workflow-redacted.json) for the shape and [`shuffle/discord-alert.py`](../shuffle/discord-alert.py) for the Python node. You'll need:
- A MISP API key (My Profile → Auth keys, in MISP)
- A Discord webhook URL (Server Settings → Integrations → Webhooks, in Discord)

Replace the placeholders in both files with your own values — **never commit real secrets**.

## 9. Attacker: Caldera

On a third Ubuntu VM (static IP `192.168.56.100`):

```bash
git clone https://github.com/mitre/caldera.git --recursive
cd caldera
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt
python server.py --insecure --build
```

Open `http://192.168.56.100:8888`, log in as `red` / `admin`. Deploy a Sandcat agent on your Windows target from **Agents → Deploy an agent**, pointing it at your Caldera server's real lab IP (not `0.0.0.0`).

Run a discovery operation (e.g. "No Adversary (manual)" with individual abilities, or a built-in adversary profile) against the target and confirm an ability executes successfully.

## 10. End-to-end check

1. Run a command on the Windows target through Caldera.
2. Confirm event 4688 appears in Kibana **Discover**.
3. Confirm the Kibana rule fires and the Shuffle workflow run shows success.
4. Confirm a Discord message arrives with host, user, command line, and matched indicator.

If something doesn't connect, check: VM network adapters are on the same host-only subnet, Windows Defender isn't blocking the Caldera agent download, and the Shuffle/MISP containers are both `Up` (`sudo docker ps`).
