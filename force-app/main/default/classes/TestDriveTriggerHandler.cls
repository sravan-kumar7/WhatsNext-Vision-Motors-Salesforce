public with sharing class TestDriveTriggerHandler {
    public static void beforeSave(List<Test_Drive__c> testDrives) {
        List<SObject> records = new List<SObject>();
        records.addAll(testDrives);
        DealerAssignmentService.assignToNearestDealer(records);
    }
}
