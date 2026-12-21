# ------------------------------------------------------------------------------
# Resource Group
# ------------------------------------------------------------------------------

resource "azurerm_resource_group" "this" {
  name     = local.resource_group_name
  location = var.location
  tags     = merge(local.common_tags, { "Component" = "Core" })
}

# ------------------------------------------------------------------------------
# Networking (VNet, Subnet, NSG, Public IP, NIC)
# ------------------------------------------------------------------------------

resource "azurerm_virtual_network" "this" {
  name                = local.vnet_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = var.vnet_address_space
  tags                = merge(local.common_tags, { "Component" = "Networking" })
}

resource "azurerm_subnet" "this" {
  name                 = local.subnet_name
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = var.subnet_address_prefixes
}

resource "azurerm_network_security_group" "this" {
  name                = local.nsg_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = merge(local.common_tags, { "Component" = "Networking" })
}

resource "azurerm_network_security_rule" "ssh" {
  name                        = "VSEDHRNSR${local.name_component}SSH001"
  priority                    = 100
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "22"
  source_address_prefixes     = var.ssh_allowed_source_prefixes
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.this.name
  network_security_group_name = azurerm_network_security_group.this.name
}

resource "azurerm_network_security_rule" "http" {
  name                        = "VSEDHRNSR${local.name_component}HTTP001"
  priority                    = 110
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "80"
  source_address_prefixes     = var.http_allowed_source_prefixes
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.this.name
  network_security_group_name = azurerm_network_security_group.this.name
}

resource "azurerm_network_security_rule" "https" {
  name                        = "VSEDHRNSR${local.name_component}HTTPS001"
  priority                    = 120
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "443"
  source_address_prefixes     = var.https_allowed_source_prefixes
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.this.name
  network_security_group_name = azurerm_network_security_group.this.name
}

resource "azurerm_network_security_rule" "app_direct" {
  count = var.allow_direct_app_port ? 1 : 0

  name                        = "VSEDHRNSR${local.name_component}APP001"
  priority                    = 130
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = tostring(var.app_port)
  source_address_prefixes     = var.app_direct_allowed_source_prefixes
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.this.name
  network_security_group_name = azurerm_network_security_group.this.name
}

resource "azurerm_subnet_network_security_group_association" "this" {
  subnet_id                 = azurerm_subnet.this.id
  network_security_group_id = azurerm_network_security_group.this.id
}

resource "azurerm_public_ip" "this" {
  name                = local.public_ip_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  allocation_method   = var.public_ip_allocation_method
  sku                 = var.public_ip_sku
  domain_name_label   = var.public_ip_domain_name_label
  tags                = merge(local.common_tags, { "Component" = "Networking" })
}

resource "azurerm_network_interface" "this" {
  name                = local.nic_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = merge(local.common_tags, { "Component" = "Networking" })

  ip_configuration {
    name                          = "VSEDHRIPC${local.name_component}001"
    subnet_id                     = azurerm_subnet.this.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.this.id
  }
}

# ------------------------------------------------------------------------------
# Linux Virtual Machine (2 GB RAM cost-optimized + Docker via cloud-init)
# ------------------------------------------------------------------------------

resource "azurerm_linux_virtual_machine" "this" {
  name                            = local.vm_name
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  size                            = var.vm_size
  admin_username                  = var.admin_username
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.this.id]
  tags                            = merge(local.common_tags, { "Component" = "Compute" })

  admin_ssh_key {
    username   = var.admin_username
    public_key = trimspace(var.ssh_public_key)
  }

  os_disk {
    name                 = "VSEDHRDSK${local.name_component}OS001"
    caching              = "ReadWrite"
    storage_account_type = var.os_disk_storage_account_type
    disk_size_gb         = var.os_disk_size_gb
  }

  source_image_reference {
    publisher = var.os_image.publisher
    offer     = var.os_image.offer
    sku       = var.os_image.sku
    version   = var.os_image.version
  }

  identity {
    type = "SystemAssigned"
  }

  custom_data = base64encode(templatefile("${path.module}/templates/cloud-init.yaml.tftpl", {
    admin_username                = var.admin_username
    enable_swap                   = var.enable_swap
    swap_size_mb                  = var.swap_size_mb
    enable_acr                    = var.enable_acr
    acr_login_server              = local.acr_login_server
    app_directory                 = var.app_directory
    app_image_full                = local.app_image_full
    app_port                      = var.app_port
    postgres_image                = var.postgres_image
    caddy_image                   = var.caddy_image
    caddy_site_address            = local.caddy_site_address
    postgres_db                   = var.postgres_db
    postgres_user                 = var.postgres_user
    postgres_password             = var.postgres_password
    app_secret_key                = var.app_secret_key
    app_admin_username            = var.app_admin_username
    app_admin_password_hash       = var.app_admin_password_hash
    app_cookie_secure             = local.effective_cookie_secure
    app_rate_limit_max_attempts   = var.app_rate_limit_max_attempts
    app_rate_limit_window_seconds = var.app_rate_limit_window_seconds
  }))
}

# ------------------------------------------------------------------------------
# Optional Auto-Shutdown Schedule
# ------------------------------------------------------------------------------

resource "azurerm_dev_test_global_vm_shutdown_schedule" "this" {
  count = var.enable_auto_shutdown ? 1 : 0

  virtual_machine_id    = azurerm_linux_virtual_machine.this.id
  location              = azurerm_resource_group.this.location
  enabled               = true
  daily_recurrence_time = var.auto_shutdown_time
  timezone              = var.auto_shutdown_timezone

  notification_settings {
    enabled = false
  }
}
