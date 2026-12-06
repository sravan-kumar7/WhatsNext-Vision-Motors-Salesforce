public with sharing class VehicleOrderTriggerHandler {
    public static void beforeSave(List<Vehicle_Order__c> orders) {
        List<SObject> recordsNeedingDealer = new List<SObject>();
        for (Vehicle_Order__c orderRecord : orders) {
            if (orderRecord.Quantity__c == null || orderRecord.Quantity__c <= 0) {
                orderRecord.Quantity__c.addError('Order quantity must be greater than zero.');
            }
            if (orderRecord.Contact__c == null || orderRecord.Vehicle__c == null) {
                orderRecord.addError('A contact and vehicle are required for an order.');
            }
            if (orderRecord.Status__c == null) {
                orderRecord.Status__c = 'Pending';
            }
            if (orderRecord.Order_Date__c == null) {
                orderRecord.Order_Date__c = System.now();
            }
            if (orderRecord.Dealer__c == null) {
                recordsNeedingDealer.add(orderRecord);
            }
        }
        DealerAssignmentService.assignToNearestDealer(recordsNeedingDealer);
    }
}
