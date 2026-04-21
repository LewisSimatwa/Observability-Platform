# Full Observability Platform on AKS

A production-grade observability platform deployed on Azure Kubernetes Service (AKS),
built with Terraform and covering all three pillars of observability: metrics, logs, and alerting.

## Stack

| Component                | Purpose                                             |
| ------------------------ | --------------------------------------------------- |
| Terraform                | Provisions all infrastructure and Helm releases     |
| AKS                      | Kubernetes cluster (Standard_DC4as_v5, 2 nodes)     |
| Prometheus Operator      | Manages Prometheus and alerting rules via CRDs      |
| Grafana                  | Dashboards, data source aggregation, contact points |
| Loki                     | Log aggregation with Azure Blob Storage backend     |
| Promtail                 | DaemonSet log collector with JSON pipeline parsing  |
| Alertmanager             | Alert routing and email delivery via Gmail SMTP     |
| Azure Blob Storage       | Persistent storage for Loki log chunks              |
| Azure Container Registry | Hosts the sample application image                  |

## Deployment

### 1. Clone and configure

```bash
git clone <your-repo-url>
cd observability-platform/terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` with your values — see the example file for required fields.

### 2. Provision infrastructure

```bash
terraform init
terraform plan
terraform apply
```

This takes 10-15 minutes. AKS provisioning is the slow step.

### 3. Configure kubectl

```bash
az aks get-credentials --resource-group rg-observability --name aks-observability
kubectl get nodes
```

Both nodes should show `Ready`.

### 4. Apply secrets

Edit `kubernetes/secrets/alertmanager-smtp-secret.yaml` with your Gmail address
and App Password (spaces removed), then:

```bash
kubectl apply -f kubernetes/secrets/alertmanager-smtp-secret.yaml

kubectl create secret generic alertmanager-email-template \
  --from-file=email.tmpl=kubernetes/alertmanager/email.tmpl \
  -n monitoring

kubectl create secret generic grafana-smtp-secret \
  -n monitoring \
  --from-literal=GF_SMTP_PASSWORD=YOUR_APP_PASSWORD
```

### 5. Apply monitoring manifests

```bash
kubectl apply -f kubernetes/monitoring/
kubectl apply -f kubernetes/dashboards/
```

### 6. Build and push the sample app

```bash
az acr login --name YOUR_ACR_NAME

docker build -t YOUR_ACR_NAME.azurecr.io/sample-app:latest apps/sample-app/
docker push YOUR_ACR_NAME.azurecr.io/sample-app:latest
```

Update `apps/sample-app/deployment.yaml` with your ACR login server, then:

```bash
kubectl apply -f apps/sample-app/deployment.yaml
```

### 7. Run the load generator

```bash
kubectl run k6 --image=grafana/k6 -n apps --restart=Never -- \
  run - < apps/load-generator/k6-script.js
```

## Accessing the UIs

```bash
# Grafana
kubectl port-forward svc/kube-prometheus-stack-grafana -n monitoring 3000:80
# Open http://localhost:3000 — login: admin / your grafana_admin_password

# Prometheus
kubectl port-forward svc/kube-prometheus-stack-prometheus -n monitoring 9090:9090
# Open http://localhost:9090

# Alertmanager
kubectl port-forward svc/kube-prometheus-stack-alertmanager -n monitoring 9093:9093
# Open http://localhost:9093
```

## Validation Checklist

### Metrics

- [ ] Prometheus UI → Status → Targets shows `sample-app` being scraped
- [ ] Grafana → Golden Signals dashboard shows latency, traffic, error rate, saturation
- [ ] SLO error budget panel shows a value between 0-100%

### Logging

- [ ] Grafana → Explore → Loki datasource → `{namespace="apps"}` returns logs
- [ ] Logs dashboard shows real-time pod logs filterable by namespace and pod
- [ ] Log volume stat panel shows info/warn/error breakdown

### Alerting

- [ ] Grafana → Alerting → Contact points → Send test notification delivers email
- [ ] Trigger a real alert: send burst of failing requests to `/error` endpoint
- [ ] Alert appears in Prometheus UI under Alerts tab (Pending → Firing)
- [ ] Email arrives with correct template and Grafana dashboard link

## Key Design Decisions

**Loki in SingleBinary mode** — appropriate for a single-cluster setup. A distributed
mode deployment would be needed at higher log volumes (>50GB/day).

**Alertmanager for Prometheus alerts, Grafana contact points for Grafana-managed alerts**
— both route through Gmail SMTP but are configured separately. Prometheus rules
use Alertmanager; Grafana UI alert rules use the Grafana contact point.

**Azure Blob Storage for Loki** — log chunks are stored in Azure Blob rather than
on-disk, meaning logs survive pod restarts and node replacements without a
distributed file system.

**Helm releases managed by Terraform** — keeps the full infrastructure in one state
file. Running `terraform destroy` tears down everything cleanly with no orphaned
Helm releases.

**Credentials never in source control** — SMTP passwords and storage keys live in
Kubernetes Secrets, referenced by Helm values via environment variables or file mounts.
The `terraform.tfvars` file is gitignored.

## Troubleshooting

**Loki pods crashlooping**
Check that both `loki-chunks` and `loki-ruler` storage containers exist in your
Azure Storage Account. Create any missing ones:

```bash
az storage container create --name loki-ruler --account-name YOUR_STORAGE_ACCOUNT
```

**Alertmanager not sending email**
The most common cause is using a regular Gmail password instead of an App Password.
Verify at `myaccount.google.com → Security → App Passwords`.
Check pod logs: `kubectl logs -n monitoring -l app=alertmanager`

**Grafana contact point "Failed to fetch"**
The Grafana pod cannot reach smtp.gmail.com. Verify outbound connectivity:

```bash
kubectl run nettest --image=busybox --rm -it --restart=Never -- nc -zv smtp.gmail.com 587
```

**ServiceMonitor not being scraped**
Confirm the ServiceMonitor is in a namespace Prometheus watches and that the
`matchLabels` selector matches the labels on your Service:

```bash
kubectl get servicemonitor -n monitoring
kubectl describe servicemonitor sample-app -n monitoring
```
