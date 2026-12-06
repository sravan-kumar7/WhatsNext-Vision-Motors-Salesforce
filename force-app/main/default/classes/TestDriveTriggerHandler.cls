public with sharing class TestDriveTriggerHandler {
    public static void beforeSave(List<Test_Drive__c> testDrives) {
        List<SObject> records = new List<SObject>();
        for (Test_Drive__c testDrive : testDrives) {
            records.add(testDrive);
        }
        DealerAssignmentService.assignToNearestDealer(records);
    }
}
