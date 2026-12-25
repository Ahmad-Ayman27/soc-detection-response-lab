# Elastic rule: Caldera Activity on DC01

An Elasticsearch query rule on the `logs-*` data view, detecting process creation tied to the lab's Caldera agent (named `splunkd.exe` to mimic a trusted process).

## Query

```
event.code : "4688" and (process.name : "splunkd.exe" or process.parent.name : "splunkd.exe")
```

Checking `process.parent.name` as well as `process.name` matters: an earlier version only caught the agent process itself starting, and missed every command it subsequently launched.

## Grouping and schedule

| Setting | Value |
| --- | --- |
| Grouped over | top 10 values of `process.command_line` |
| Threshold | count above 0 |
| Time window | last 5 minutes |
| Schedule | every 1 minute |
| Documents sent | up to 100 |

## Action

- **Run when:** Query matched
- **Action frequency:** For each alert, **On status changes** (not "On check intervals" — that setting caused the same command to re-alert on every check while still inside the lookback window)

## Payload sent to the Shuffle webhook

```json
{
  "rule_name": "{{rule.name}}",
  "host": "{{context.hits.0._source.host.name}}",
  "host_ips": "{{context.hits.0._source.host.ip}}",
  "user": "{{context.hits.0._source.user.name}}",
  "process_name": "{{context.hits.0._source.process.name}}",
  "parent_name": "{{context.hits.0._source.process.parent.name}}",
  "command_line": "{{context.hits.0._source.process.command_line}}"
}
```

Note: `{{context.hits}}` is correct for Elasticsearch query rules. `{{context.alerts}}` is the equivalent for Security rules and does not work here.
