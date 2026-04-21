resource "helm_release" "kube_prometheus_stack" {
  depends_on = [kubernetes_namespace.monitoring]

  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  namespace  = "monitoring"
  version    = "58.2.2"

  values = [file("${path.module}/../helm-values/kube-prometheus-stack.yaml")]

  set_sensitive {
    name  = "grafana.adminPassword"
    value = var.grafana_admin_password
  }

  timeout = 600
}

resource "helm_release" "loki" {
  depends_on = [kubernetes_namespace.logging, kubernetes_secret.loki_storage]
  name       = "loki"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki"
  namespace  = "logging"
  version    = "6.6.2"
  values = [templatefile("${path.module}/../helm-values/loki.yaml", {
    STORAGE_ACCOUNT_NAME = var.storage_account_name
    STORAGE_ACCOUNT_KEY  = var.storage_account_key
  })]
  timeout = 300
}

resource "helm_release" "promtail" {
  depends_on = [helm_release.loki]

  name       = "promtail"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "promtail"
  namespace  = "logging"
  version    = "6.15.5"

  values = [file("${path.module}/../helm-values/promtail.yaml")]

  timeout = 300
}