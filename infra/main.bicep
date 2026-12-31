targetScope = 'resourceGroup'

param location string
param serviceBusName string
param queueName string = 'orders'
param duplicateDetection bool
param maxDeliveryCount int = 3
param storageAccountName string
param containerName string = 'processed-orders'
param runtimeStorageName string = 'stordrt${uniqueString(resourceGroup().id)}'
param logicAppName string
param planName string
param hostLocation string = location

resource serviceBus 'Microsoft.ServiceBus/namespaces@2024-01-01' = {
  name: serviceBusName
  location: location
  sku: {
    name: 'Standard'
  }
}

resource ordersQueue 'Microsoft.ServiceBus/namespaces/queues@2024-01-01' = {
  parent: serviceBus
  name: queueName
  properties: {
    maxDeliveryCount: maxDeliveryCount
    lockDuration: 'PT1M'
    requiresDuplicateDetection: duplicateDetection
    duplicateDetectionHistoryTimeWindow: 'PT10M'
    defaultMessageTimeToLive: 'P14D'
    deadLetteringOnMessageExpiration: false
    maxSizeInMegabytes: 1024
    enablePartitioning: false
  }
}

resource ordersStorage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: ordersStorage
  name: 'default'
}

resource ordersContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: containerName
  properties: {
    publicAccess: 'None'
  }
  dependsOn: [
    // ordersStorage
  ]
}

resource runtimeStorage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: runtimeStorageName
  location: hostLocation
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    allowBlobPublicAccess: false
    allowSharedKeyAccess: true
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
  }
}

resource logicAppPlan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: planName
  location: hostLocation
  kind: 'elastic'
  sku: {
    name: 'WS1'
    tier: 'WorkflowStandard'
    capacity: 1
  }
  properties: {
    reserved: false
    elasticScaleEnabled: true
  }
}

var runtimeConnectionString = 'DefaultEndpointsProtocol=https;AccountName=${runtimeStorage.name};AccountKey=${runtimeStorage.listKeys().keys[0].value};EndpointSuffix=${environment().suffixes.storage}'

resource logicApp 'Microsoft.Web/sites@2024-04-01' = {
  name: logicAppName
  location: hostLocation
  kind: 'functionapp,workflowapp'

  identity: {
    type: 'SystemAssigned'
  }

  properties: {
    serverFarmId: logicAppPlan.id
    httpsOnly: true

    siteConfig: {
      appSettings: [
        {
          name: 'APP_KIND'
          value: 'workflowApp'
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'dotnet'
        }
        {
          name: 'WEBSITE_NODE_DEFAULT_VERSION'
          value: '~22'
        }
        {
          name: 'AzureWebJobsStorage'
          value: runtimeConnectionString
        }
        {
          name: 'WEBSITE_CONTENTAZUREFILECONNECTIONSTRING'
          value: runtimeConnectionString
        }
        {
          name: 'WEBSITE_CONTENTSHARE'
          value: logicAppName
        }
        {
          name: 'serviceBus_fullyQualifiedNamespace'
          value: '${serviceBus.name}.servicebus.windows.net'
        }
        {
          name: 'serviceBus_11_fullyQualifiedNamespace'
          value: '${serviceBus.name}.servicebus.windows.net'
        }
        {
          name: 'AzureBlob_blobStorageEndpoint'
          value: ordersStorage.properties.primaryEndpoints.blob
        }
        {
          name: 'FUNCTIONS_INPROC_NET8_ENABLED'
          value: '1'
        }
        {
          name: 'LOGIC_APPS_CUSTOMCODE_DOTNETVERSION'
          value: 'net10.0'
        }
        {
          name: 'WORKFLOWS_TENANT_ID'
          value: tenant().tenantId
        }
        {
          name: 'WORKFLOWS_SUBSCRIPTION_ID'
          value: subscription().subscriptionId
        }
        {
          name: 'WORKFLOWS_RESOURCE_GROUP_NAME'
          value: resourceGroup().name
        }
        {
          name: 'WORKFLOWS_LOCATION_NAME'
          value: location
        }
        {
          name: 'WORKFLOWS_MANAGEMENT_BASE_URI'
          value: environment().resourceManager
        }
        {
          name: 'Workflows.DynamicConnection.DefaultAuthenticationAudience'
          value: environment().authentication.audiences[0]
        }
      ]
    }
  }
}


var serviceBusRoles = [
  '69a216fc-b8fb-44d8-bc22-1f3c2cd27a39'
  '4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0'
]

resource serviceBusAssignments 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for roleId in serviceBusRoles: {
    name: guid(ordersQueue.id, logicApp.id, roleId)
    scope: ordersQueue
    properties: {
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleId)
      principalId: logicApp.identity.principalId
      principalType: 'ServicePrincipal'
    }
  }
]

var blobContributorRole = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'

resource blobAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(ordersContainer.id, logicApp.id, blobContributorRole)
  scope: ordersContainer
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobContributorRole)
    principalId: logicApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}
