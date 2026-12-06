public class VehicleOrderTriggerHandler {

    public static void handleTrigger(
        List<Vehicle_Order__c> newOrders,
        Map<Id, Vehicle_Order__c> oldOrders,
        Boolean isBefore,
        Boolean isAfter,
        Boolean isInsert,
        Boolean isUpdate
    ) {

        if (isBefore && (isInsert || isUpdate)) {
            preventOrderIfOutOfStock(newOrders, oldOrders);
        }

        if (isAfter && (isInsert || isUpdate)) {
            updateStockOnOrderPlacement(newOrders, oldOrders);
        }
    }

    private static Boolean isNewlyConfirmed(
        Vehicle_Order__c ord,
        Map<Id, Vehicle_Order__c> oldOrders
    ) {
        return ord.Status__c == 'Confirmed' &&
            (oldOrders == null ||
             oldOrders.get(ord.Id).Status__c != 'Confirmed');
    }

    private static void preventOrderIfOutOfStock(
        List<Vehicle_Order__c> orders,
        Map<Id, Vehicle_Order__c> oldOrders
    ) {

        Set<Id> vehicleIds = new Set<Id>();
        List<Vehicle_Order__c> ordersToCheck =
            new List<Vehicle_Order__c>();

        for (Vehicle_Order__c ord : orders) {

            Vehicle_Order__c oldOrd =
                oldOrders == null ? null : oldOrders.get(ord.Id);

            if (oldOrd != null &&
                oldOrd.Status__c == 'Confirmed' &&
                oldOrd.Vehicle__c != ord.Vehicle__c) {

                ord.addError(
                    'Cannot change the vehicle of a confirmed order.'
                );
                continue;
            }

            if (oldOrd == null ||
                isNewlyConfirmed(ord, oldOrders) ||
                oldOrd.Vehicle__c != ord.Vehicle__c) {

                if (ord.Vehicle__c == null) {
                    ord.addError('Please select a vehicle.');
                } else {
                    vehicleIds.add(ord.Vehicle__c);
                    ordersToCheck.add(ord);
                }
            }
        }

        if (vehicleIds.isEmpty()) {
            return;
        }

        Map<Id, Vehicle__c> vehicleMap =
            new Map<Id, Vehicle__c>([
                SELECT Id, Stock_Quantity__c
                FROM Vehicle__c
                WHERE Id IN :vehicleIds
                FOR UPDATE
            ]);

        for (Vehicle_Order__c ord : ordersToCheck) {

            Vehicle__c vehicle =
                vehicleMap.get(ord.Vehicle__c);

            if (vehicle == null ||
                vehicle.Stock_Quantity__c == null ||
                vehicle.Stock_Quantity__c <= 0) {

                ord.addError(
                    'This vehicle is out of stock. Order cannot be placed.'
                );

            } else if (isNewlyConfirmed(ord, oldOrders)) {

                vehicle.Stock_Quantity__c -= 1;
            }
        }
    }

    private static void updateStockOnOrderPlacement(
        List<Vehicle_Order__c> orders,
        Map<Id, Vehicle_Order__c> oldOrders
    ) {

        Set<Id> vehicleIds = new Set<Id>();

        for (Vehicle_Order__c ord : orders) {

            if (ord.Vehicle__c != null &&
                isNewlyConfirmed(ord, oldOrders)) {

                vehicleIds.add(ord.Vehicle__c);
            }
        }

        if (vehicleIds.isEmpty()) {
            return;
        }

        Map<Id, Vehicle__c> vehicleMap =
            new Map<Id, Vehicle__c>([
                SELECT Id, Stock_Quantity__c
                FROM Vehicle__c
                WHERE Id IN :vehicleIds
                FOR UPDATE
            ]);

        Map<Id, Vehicle__c> vehiclesToUpdate =
            new Map<Id, Vehicle__c>();

        for (Vehicle_Order__c ord : orders) {

            if (!isNewlyConfirmed(ord, oldOrders)) {
                continue;
            }

            Vehicle__c vehicle =
                vehicleMap.get(ord.Vehicle__c);

            if (vehicle != null &&
                vehicle.Stock_Quantity__c != null &&
                vehicle.Stock_Quantity__c > 0) {

                vehicle.Stock_Quantity__c -= 1;

                vehiclesToUpdate.put(vehicle.Id, vehicle);

            } else {

                ord.addError('Insufficient vehicle stock.');
            }
        }

        if (!vehiclesToUpdate.isEmpty()) {
            update vehiclesToUpdate.values();
        }
    }
}