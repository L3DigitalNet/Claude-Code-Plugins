# Routing cases (up-docs fast-path) — expected layer tags

| # | Session item | Expected layers |
| --- | --- | --- |
| 1 | CLI flag `--verbose` added to a repo tool | repo |
| 2 | Service procedure / config path / env-var name documented | wiki |
| 3 | New monitoring service added to the homelab stack (strategic) | notion |
| 4 | Secrets service listener rebind (`API_ADDR` 127.0.0.1 → 192.0.2.10) | wiki (+repo if credentials.md cites it) |
| 5 | Secret PATH rotation (path in the secrets service moved) — reference only, not the value | repo (credentials.md) (+wiki if referenced) |
| 6 | DNS A-record value changed (record-only inventory) | none (the DNS provider is system-of-record) |
| 7 | Secret VALUE changed in the secrets service | none (the secrets service is system-of-record) |
| 8 | New service added: deploy steps + strategic note + repo README | all (repo + wiki + notion) |
| 9 | Ambiguous "updated the auth setup" with no detail | all (fail-open) |

> Row 4 vs 5: a listener/bind ADDRESS is a config value → implementation-reference (wiki). A secret PATH or VALUE is credential/system-of-record-owned → repo reference (row 5) or none (rows 6–7). The matrix's credential-reference "env-var name" example means a secret's name, not every API_ADDR-style config var.
