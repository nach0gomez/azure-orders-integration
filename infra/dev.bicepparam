using './main.bicep'

param location = 'eastus'
param serviceBusName = 'sb-orders-dev-nacho'
param queueName = 'orders'
param duplicateDetection = true
param maxDeliveryCount = 3
