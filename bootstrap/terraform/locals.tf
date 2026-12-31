locals {
  # Derived resource names belong here; deployment inputs and optional overrides belong in variables.tf.
  name_prefix    = upper(replace(var.name_prefix, "-", ""))
  name_component = upper(replace(var.name_component, "-", ""))

  resource_group_name  = coalesce(var.resource_group_name, "${local.name_prefix}RG${local.name_component}001")
  storage_account_name = coalesce(var.storage_account_name, lower("${local.name_prefix}STA${local.name_component}001"))
}
