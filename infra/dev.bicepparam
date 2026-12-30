using './main.bicep'

param location = 'eastus'
param serviceBusName = 'sb-orders-dev-nacho'
param queueName = 'orders'
param duplicateDetection = true
param maxDeliveryCount = 3
param storageAccountName = 'stordersdevnacho'
param containerName = 'processed-orders'
param logicAppName = 'la-orders-dev-nacho'
param planName = 'wsp-orders-dev'
param hostLocation = 'chilecentral'
