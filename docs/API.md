### API

| Method and path | Token | Purpose |
|---|---|---|
| GET /api/faults | no | Latest 100 faults |
| POST /api/faults | yes | Report a fault |
| POST /api/faults/{id}/resolve | yes | Mark a fault resolved |
| GET /healthz, /readyz | no | Liveness and database readiness |
| GET /metrics | no | Application metrics |

Send the token in the `X-API-Token` header.