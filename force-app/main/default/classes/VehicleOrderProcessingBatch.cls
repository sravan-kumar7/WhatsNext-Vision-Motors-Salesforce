public with sharing class VehicleOrderProcessingBatch
    implements Database.Batchable<Vehicle_Order__c> {
    public Database.QueryLocator start(Database.BatchableContext context) {
        return Database.getQueryLocator([
            SELECT Id, Vehicle__c, Dealer__c, Quantity__c, Status__c
            FROM Vehicle_Order__c
            WHERE Status__c = 'Pending'
            ORDER BY CreatedDate, Id
        ]);
    }

    public void execute(
        Database.BatchableContext context,
        List<Vehicle_Order__c> batchOrders
    ) {
        Set<Id> orderIds = new Set<Id>();
        for (Vehicle_Order__c orderRecord : batchOrders) {
            orderIds.add(orderRecord.Id);
        }
        List<Vehicle_Order__c> orders = [
            SELECT Id, Vehicle__c, Dealer__c, Quantity__c, Status__c
            FROM Vehicle_Order__c
            WHERE Id IN :orderIds AND Status__c = 'Pending'
            FOR UPDATE
        ];
        if (orders.isEmpty()) {
            return;
        }

        Set<Id> vehicleIds = new Set<Id>();
        Set<Id> dealerIds = new Set<Id>();
        for (Vehicle_Order__c orderRecord : orders) {
            vehicleIds.add(orderRecord.Vehicle__c);
            dealerIds.add(orderRecord.Dealer__c);
        }

        Map<String, Inventory__c> inventoryByPair = new Map<String, Inventory__c>();
        for (Inventory__c inventory : [
            SELECT Id, Vehicle__c, Dealer__c, Quantity_Available__c
            FROM Inventory__c
            WHERE Vehicle__c IN :vehicleIds AND Dealer__c IN :dealerIds
            FOR UPDATE
        ]) {
            inventoryByPair.put(pairKey(inventory.Vehicle__c, inventory.Dealer__c), inventory);
        }

        Map<Id, Inventory__c> changedInventory = new Map<Id, Inventory__c>();
        for (Vehicle_Order__c orderRecord : orders) {
            Inventory__c inventory =
                inventoryByPair.get(pairKey(orderRecord.Vehicle__c, orderRecord.Dealer__c));
            if (inventory == null
                || inventory.Quantity_Available__c == null
                || inventory.Quantity_Available__c < orderRecord.Quantity__c) {
                orderRecord.Status__c = 'Rejected';
            } else {
                inventory.Quantity_Available__c -= orderRecord.Quantity__c;
                changedInventory.put(inventory.Id, inventory);
                orderRecord.Status__c = 'Confirmed';
            }
        }
        if (!changedInventory.isEmpty()) {
            update changedInventory.values();
        }
        update orders;
    }

    public void finish(Database.BatchableContext context) {
    }

    private static String pairKey(Id vehicleId, Id dealerId) {
        return String.valueOf(vehicleId) + ':' + String.valueOf(dealerId);
    }
}
