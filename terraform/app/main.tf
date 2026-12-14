resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.namespace
  }
}

resource "kubernetes_secret_v1" "db" {
  metadata {
    name      = "db-credentials"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }
  data = {
    POSTGRES_USER     = var.postgres_user
    POSTGRES_PASSWORD = var.postgres_password
    POSTGRES_DB       = var.postgres_db
  }
}

resource "kubernetes_config_map_v1" "db_init" {
  metadata {
    name      = "db-init"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }
  data = {
    "init.sql" = file("${path.module}/../../db/init.sql")
  }
}

resource "kubernetes_config_map_v1" "web_files" {
  metadata {
    name      = "web-files"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }
  data = {
    "nginx.conf" = file("${path.module}/../../web/nginx.conf")
    "index.html" = file("${path.module}/../../web/index.html")
  }
}
