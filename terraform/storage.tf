resource "azurerm_storage_account" "loki" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  tags = {
    purpose = "loki-chunks"
  }
}

resource "azurerm_storage_container" "loki_chunks" {
  name                  = "loki-chunks"
  storage_account_name  = azurerm_storage_account.loki.name
  container_access_type = "private"
}

# Push the connection string into a Kubernetes secret so Loki can read it
resource "kubernetes_secret" "loki_storage" {
  depends_on = [azurerm_kubernetes_cluster.main]

  metadata {
    name      = "loki-azure-storage"
    namespace = kubernetes_namespace.logging.metadata[0].name
  }

  data = {
    connection_string = azurerm_storage_account.loki.primary_connection_string
    account_name      = azurerm_storage_account.loki.name
    account_key       = azurerm_storage_account.loki.primary_access_key
  }
}