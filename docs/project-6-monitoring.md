# Project 6: monitoring and alerting with Prometheus and Grafana

## Purpose

Know when users are affected before they report it, and prove each alert works by breaking the system on purpose.

## What I built

- **Metrics in the API:** `prometheus-flask-exporter` exposes request counts and a latency histogram on `/metrics` (gunicorn runs 1 worker with 4 threads, because separate workers keep separate counters).
- **kube-prometheus-stack** (Helm chart 96.7.0) installed by an Argo CD Application, with everything else in `monitoring/` synced by a second Application.
- **ServiceMonitor:** scrapes the API Service's `http` port every 15 seconds.
- **RED dashboard as code:** a ConfigMap that Grafana's sidecar loads, with three PromQL panels: request rate, error ratio (`or vector(0)` so no errors shows 0, not "no data"), and p95 latency.
- **Five alert rules** (PrometheusRule), each watching a different layer:

| Alert | Fires when | Severity |
|---|---|---|
| `ApiHighErrorRatio` | more than 5% of requests return 5xx for 5 min | warning |
| `ApiSlow` | p95 latency above 250 ms for 5 min | warning |
| `ApiDown` | Prometheus can reach the target but the scrape fails | critical |
| `ApiNoReadyPods` | no API pod is ready to serve | critical |
| `ApiMetricsMissing` | the API's metrics are gone entirely (`absent(up)`) | critical |

![RED dashboard in steady state: ~4.3 req/s, 0% errors, p95 50–65 ms](images/grafana-red.png)

## Break-it tests (and what they changed)

| Broke | What happened | Fix |
|---|---|---|
| Database scaled to 0 via Git | API pods went NotReady; the error alert fired only because readiness probes were counted; `ApiDown` stayed silent (pods alive) | added `ApiNoReadyPods` |
| `time.sleep(0.3)` in the API | p95 rose from about 60 ms to about 450 ms; no alert measured speed | added `ApiSlow` |
| Wrong ServiceMonitor port | the target disappeared, so `up == 0` matched nothing and `ApiDown` stayed silent | added `ApiMetricsMissing` |

Every break was a Git commit, undone with `git revert`, so the history shows both the outage and the recovery.

## Fresh-machine test

Before tagging, I rebuilt everything on a blank VM with `bash scripts/bootstrap.sh`. The app came up with one command, and the test found two bugs that the already-configured VM had hidden:

| Symptom | Cause | Fix |
|---|---|---|
| `bootstrap.sh: line 16: -: command not found` | an Ansible line (`- import_playbook: ci.yml`) had ended up in the shell script, and `site.yml` imported `ci.yml` twice | moved it back to `site.yml`, once; `bash -n` checks scripts before pushing |
| Monitoring stuck at Progressing; no Prometheus StatefulSet | the operator started before its `prometheuses` CRD was ready, and it only checks for CRDs at startup | `up.sh` waits for the CRD, then restarts the operator once (harmless if it wasn't needed). The proper GitOps fix is to install the CRDs in an earlier Argo CD sync wave |

## What I learned

- `up` means "the process can be scraped", not "users are served".
- Prometheus treats missing data as "no problem": alert on absence explicitly.
- Rate-based alerts start late and clear late; state-based ones react in about a minute.
- p95 from a histogram is an estimate within its bucket; put bucket edges at the thresholds you care about.
- Critical is for total outages; slow or partly failing is a warning.
- Validate YAML before pushing: one wrong indent left Argo CD unable to sync the alert rules.
