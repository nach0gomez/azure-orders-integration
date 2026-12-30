targetScope = 'resourceGroup'

param location string
param serviceBusName string
param queueName string = 'orders'
param duplicateDetection bool
param maxDeliveryCount int = 3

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
  }
}
