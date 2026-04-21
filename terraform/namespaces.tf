resource "kubernetes_namespace" "monitoring" {
  depends_on = [azurerm_kubernetes_cluster.main]
  metadata { name = "monitoring" }
}

resource "kubernetes_namespace" "logging" {
  depends_on = [azurerm_kubernetes_cluster.main]
  metadata { name = "logging" }
}

resource "kubernetes_namespace" "tracing" {
  depends_on = [azurerm_kubernetes_cluster.main]
  metadata { name = "tracing" }
}

resource "kubernetes_namespace" "apps" {
  depends_on = [azurerm_kubernetes_cluster.main]
  metadata { name = "apps" }
}