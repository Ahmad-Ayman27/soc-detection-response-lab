# Shuffle "Execute python" node. Posts an enriched alert to Discord only when
# the MISP search (the preceding Http node) returned a match.
#
# SECRET: replace DISCORD_WEBHOOK_URL with your own webhook before running.
# Never commit a real webhook URL to this file.

import json
import requests

url = "DISCORD_WEBHOOK_URL"  # https://discord.com/api/webhooks/...

alert = json.loads(r'''$exec''')
matches = json.loads(r'''$http_1.body.response''')["Attribute"]

if not matches:
    print("No MISP match, nothing sent")
else:
    text = "\n".join([
        "ALERT: MISP match",
        "Rule: " + alert.get("rule_name", "-"),
        "Host: " + alert.get("host", "-"),
        "User: " + alert.get("user", "-"),
        "Command: " + alert.get("command_line", "-"),
        "Matched: " + ", ".join(m["value"] for m in matches),
    ])
    r = requests.post(
        url,
        json={"content": text[:1900], "allowed_mentions": {"parse": []}},
        timeout=10,
    )
    print(r.status_code, r.text)
