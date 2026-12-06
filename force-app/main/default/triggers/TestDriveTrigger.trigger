trigger TestDriveTrigger on Test_Drive__c (before insert, before update) {
    TestDriveTriggerHandler.beforeSave(Trigger.new);
}
