output "id" {
  description = "ID del ACR."
  value       = module.registry.id
}

output "login_server" {
  description = "Login server (variable ACR_LOGIN_SERVER)."
  value       = module.registry.login_server
}
