terraform {
  required_providers {
    test = {
      source = "terraform.io/builtin/test"
    }
    aviatrix = {
      source = "aviatrixsystems/aviatrix"
    }
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}

provider "aviatrix" {}

provider "azurerm" {
  features {}
}

module "non_ha" {
  source = "../.."

  cloud    = "azure"
  name     = "non-ha"
  region   = "West Europe"
  cidr     = "10.1.101.0/24"
  account  = "Azure"
  attached = false
  ha_gw    = false
}

module "ha" {
  source = "../.."

  cloud    = "azure"
  name     = "ha"
  region   = "West Europe"
  cidr     = "10.1.102.0/24"
  account  = "Azure"
  attached = false
}

resource "test_assertions" "cloud_type_non_ha" {
  component = "cloud_type_non_ha"

  equal "cloud_type_non_ha" {
    description = "Module output is equal to check map."
    got         = module.non_ha.spoke_gateway.cloud_type
    want        = 8
  }
}

resource "test_assertions" "cloud_type_ha" {
  component = "cloud_type_ha"

  equal "cloud_type_ha" {
    description = "Module output is equal to check map."
    got         = module.ha.spoke_gateway.cloud_type
    want        = 8
  }
}

#Extended zone test. Requires an Azure subscription that is allowed to use the Perth extended zone. The VNet has to be brought, as the module can not create it in an extended zone yet.
resource "azurerm_resource_group" "extended_zone" {
  name     = "spoke-extended-zone-test"
  location = "Australia East"
}

resource "azurerm_virtual_network" "extended_zone" {
  name                = "spoke-extended-zone-test"
  location            = azurerm_resource_group.extended_zone.location
  resource_group_name = azurerm_resource_group.extended_zone.name
  address_space       = ["10.1.103.0/24"]
  edge_zone           = "perth"
}

resource "azurerm_subnet" "extended_zone" {
  name                            = "gateway-subnet"
  resource_group_name             = azurerm_resource_group.extended_zone.name
  virtual_network_name            = azurerm_virtual_network.extended_zone.name
  address_prefixes                = ["10.1.103.0/25"]
  default_outbound_access_enabled = false
}

module "extended_zone" {
  source = "../.."

  cloud         = "azure"
  name          = "extended-zone"
  region        = "Australia East"
  account       = "Azure"
  attached      = false
  extended_zone = "perth"

  use_existing_vpc = true
  vpc_id           = format("%s:%s:%s", azurerm_virtual_network.extended_zone.name, azurerm_resource_group.extended_zone.name, azurerm_virtual_network.extended_zone.guid)
  gw_subnet        = azurerm_subnet.extended_zone.address_prefixes[0]
  hagw_subnet      = azurerm_subnet.extended_zone.address_prefixes[0]

  depends_on = [azurerm_subnet.extended_zone]
}

resource "test_assertions" "extended_zone" {
  component = "extended_zone"

  equal "extended_zone" {
    description = "Spoke gateway is deployed in the extended zone."
    got         = module.extended_zone.spoke_gateway.extended_zone
    want        = "perth"
  }
}
