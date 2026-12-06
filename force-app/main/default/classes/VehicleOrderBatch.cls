global class VehicleOrderBatch implements Database.Batchable<sObject> {

    global Database.QueryLocator start(Database.BatchableContext bc) {

        return Database.getQueryLocator([
            SELECT Id, Status__c, Vehicle__c
            FROM Vehicle_Order__c
            WHERE Status__c = 'Pending'
        ]);
    }

    global void execute(
        Database.BatchableContext bc,
        List<sObject> scope
    ) {

        Set<Id> orderIds = new Set<Id>();

        for (sObject record : scope) {
            orderIds.add(record.Id);
        }

        List<Vehicle_Order__c> pendingOrders = [
            SELECT Id, Status__c, Vehicle__c
            FROM Vehicle_Order__c
            WHERE Id IN :orderIds
            AND Status__c = 'Pending'
            FOR UPDATE
        ];

        Set<Id> vehicleIds = new Set<Id>();

        for (Vehicle_Order__c ord : pendingOrders) {

            if (ord.Vehicle__c != null) {
                vehicleIds.add(ord.Vehicle__c);
            }
        }

        if (vehicleIds.isEmpty()) {
            return;
        }

        Map<Id, Vehicle__c> vehicleStockMap =
            new Map<Id, Vehicle__c>([
                SELECT Id, Stock_Quantity__c
                FROM Vehicle__c
                WHERE Id IN :vehicleIds
                FOR UPDATE
            ]);

        List<Vehicle_Order__c> ordersToUpdate =
            new List<Vehicle_Order__c>();

        for (Vehicle_Order__c ord : pendingOrders) {

            Vehicle__c vehicle =
                vehicleStockMap.get(ord.Vehicle__c);

            if (vehicle != null &&
                vehicle.Stock_Quantity__c != null &&
                vehicle.Stock_Quantity__c > 0) {

                ord.Status__c = 'Confirmed';

                // Track available stock in memory
                vehicle.Stock_Quantity__c -= 1;

                ordersToUpdate.add(ord);
            }
        }

        if (!ordersToUpdate.isEmpty()) {
            update ordersToUpdate;
        }
    }

    global void finish(Database.BatchableContext bc) {

        System.debug('Vehicle order batch job completed.');
    }
}