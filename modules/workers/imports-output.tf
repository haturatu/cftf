output "import_inputs" {
  value = {
    account_id     = var.account_id
    workers        = var.workers
    worker_crons   = var.worker_crons
    worker_routes  = var.worker_routes
    worker_domains = var.worker_domains
  }
}
