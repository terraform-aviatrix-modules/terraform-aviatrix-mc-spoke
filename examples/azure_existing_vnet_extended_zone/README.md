### Usage Example Azure Existing VNET Spoke in an Extended Zone

In this example, the module deploys the Aviatrix spoke gateways in an Azure Extended Zone, in an existing VNET that was created in that extended zone.

The module can not create the VNET in an extended zone yet (this requires provider 11.0), so the VNET has to be created outside of the module and `use_existing_vpc` must be set to `true`. The `extended_zone` variable is passed to the spoke gateways (primary and HA). The `region` is the parent region of the extended zone.

```hcl
variable "region" {
  default = "Australia East" #Parent region of the extended zone.
}

variable "extended_zone" {
  default = "perth"
}

variable "name" {
  default = "App1"
}

resource "azurerm_resource_group" "this" {
  name     = var.name
  location = var.region
}

#The VNet must be created in the extended zone. A normal VNet can not span into an extended zone.
resource "azurerm_virtual_network" "this" {
  name                = var.name
  location            = var.region
  resource_group_name = azurerm_resource_group.this.name
  address_space       = ["10.2.0.0/16"]
  edge_zone           = var.extended_zone
}

#Subnets in an extended zone VNet only accept false or null for default_outbound_access_enabled.
resource "azurerm_subnet" "gw" {
  name                            = "gateway-subnet"
  resource_group_name             = azurerm_resource_group.this.name
  virtual_network_name            = azurerm_virtual_network.this.name
  address_prefixes                = ["10.2.101.0/24"]
  default_outbound_access_enabled = false
}

module "spoke_azure_1" {
  source  = "terraform-aviatrix-modules/mc-spoke/aviatrix"
  version = "10.2.0"

  cloud          = "Azure"
  name           = var.name
  region         = var.region
  account        = "Azure-Account"
  transit_gw     = "avx-australia-east-transit"
  network_domain = "green"
  extended_zone  = var.extended_zone

  #Creating the VNet in an extended zone is not supported by the module yet. Bring your own VNet.
  use_existing_vpc = true
  vpc_id           = format("%s:%s:%s", azurerm_virtual_network.this.name, azurerm_resource_group.this.name, azurerm_virtual_network.this.guid)
  gw_subnet        = azurerm_subnet.gw.address_prefixes[0]
  hagw_subnet      = azurerm_subnet.gw.address_prefixes[0] #Can be the same subnet, as in Azure subnets stretch AZ's.

  depends_on = [azurerm_subnet.gw]
}
```
