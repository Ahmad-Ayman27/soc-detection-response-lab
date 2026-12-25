# Detection-to-Response Home SOC Lab

**From a Caldera attack on an Active Directory domain controller to a threat-intel-enriched Discord alert, fully automated with Elastic, MISP and Shuffle.**

![Architecture](docs/screenshots/01-architecture.png)

## What this does

1. [MITRE Caldera](https://github.com/mitre/caldera) runs real adversary techniques against a Windows domain controller.
2. [Elastic](https://www.elastic.co/) detects them from native Windows audit logs (event 4688), no Sysmon required.
3. A detection rule webhooks [Shuffle](https://github.com/Shuffle/Shuffle) (self-hosted SOAR).
4. Shuffle queries [MISP](https://github.com/MISP/MISP) for a matching threat indicator.
5. A match produces an enriched Discord alert with host, user, full command line, and matched indicator.

Verified end to end on December 23, 2026 with a real Caldera command (`Get-WmiObject -Class Win32_UserAccount`).

## Full write-up

The complete write-up, with architecture, detection engineering detail, troubleshooting log and roadmap, is in [`docs/write-up.pdf`](docs/write-up.pdf).

## Repo layout

```
.
├── README.md
├── LICENSE
├── docs/
│   ├── write-up.pdf
│   └── screenshots/
├── detections/
│   └── caldera-activity-dc01.md       # Elastic rule definition
├── windows/
│   └── enable-audit-policy.ps1        # audit policy + command-line logging
├── shuffle/
│   ├── workflow-redacted.json         # Shuffle workflow export, secrets removed
│   └── discord-alert.py               # the Shuffle Python node
└── scripts/
    └── install-elk.sh                 # Elasticsearch + Kibana + Fleet setup
```
## Installation

Step-by-step setup instructions are in [`docs/INSTALLATION.md`](docs/INSTALLATION.md).

## Stack

| Layer | Technology |
| --- | --- |
| Directory | Windows Server, Active Directory, DNS |
| SIEM | Elasticsearch, Kibana, Fleet 9.6.0 |
| Threat intel | MISP 3.0.1 |
| SOAR | Shuffle (self-hosted) |
| Attacker | MITRE Caldera |
| Platform | Ubuntu Server 26.04 LTS, Docker |
| Notification | Discord webhook |

## MITRE ATT&CK coverage

| Behaviour | Technique |
| --- | --- |
| Caldera agent named to blend in | T1036.005 Masquerading: Match Legitimate Name |
| Account enumeration via WMI | T1087 Account Discovery |
| Scheduled task creation (planned) | T1053.005 Scheduled Task |

## Limitations

- Detection covers processes that are, or were started by, the lab's Caldera agent binary name.
- The MISP match is a lab indicator created for this project, not live threat intelligence.
- Response is notification only — nothing is blocked or remediated automatically (yet — see Roadmap).

## Roadmap

- [ ] Persistence detection (scheduled tasks)
- [ ] Lateral movement detection (second Windows target)
- [ ] Automated containment via Shuffle
- [ ] Migrate SIEM to Splunk
- [ ] Real threat intel feeds in MISP

## Author

**Eng. Ahmad** — SOC / Detection Engineering
[LinkedIn](https://www.linkedin.com/in/ahmad-ayman-728ba5258/) · [GitHub](https://github.com/Ahmad-Ayman27)
