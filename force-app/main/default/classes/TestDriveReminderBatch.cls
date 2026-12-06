public with sharing class TestDriveReminderBatch
    implements Database.Batchable<Test_Drive__c> {
    public Database.QueryLocator start(Database.BatchableContext context) {
        Datetime nowValue = System.now();
        Datetime reminderCutoff = nowValue.addHours(24);
        return Database.getQueryLocator([
            SELECT Id, Contact__c, Scheduled_At__c, Contact__r.Email,
                Vehicle__r.Name, Dealer__r.Name
            FROM Test_Drive__c
            WHERE Status__c = 'Scheduled'
                AND Reminder_Sent__c = false
                AND Scheduled_At__c >= :nowValue
                AND Scheduled_At__c <= :reminderCutoff
                AND Contact__r.Email != null
        ]);
    }

    public void execute(Database.BatchableContext context, List<Test_Drive__c> batchTestDrives) {
        Set<Id> testDriveIds = new Set<Id>();
        for (Test_Drive__c testDrive : batchTestDrives) {
            testDriveIds.add(testDrive.Id);
        }
        Datetime nowValue = System.now();
        Datetime reminderCutoff = nowValue.addHours(24);
        List<Test_Drive__c> testDrives = [
            SELECT Id, Contact__c, Scheduled_At__c, Contact__r.Email,
                Vehicle__r.Name, Dealer__r.Name
            FROM Test_Drive__c
            WHERE Id IN :testDriveIds
                AND Status__c = 'Scheduled'
                AND Reminder_Sent__c = false
                AND Scheduled_At__c >= :nowValue
                AND Scheduled_At__c <= :reminderCutoff
                AND Contact__r.Email != null
            FOR UPDATE
        ];
        if (testDrives.isEmpty()) {
            return;
        }

        List<Messaging.SingleEmailMessage> messages = new List<Messaging.SingleEmailMessage>();
        for (Test_Drive__c testDrive : testDrives) {
            Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
            message.setTargetObjectId((Id) testDrive.get('Contact__c'));
            message.setSaveAsActivity(false);
            message.setSubject('Reminder: your upcoming vehicle test drive');
            message.setPlainTextBody(
                'Your ' + testDrive.Vehicle__r.Name + ' test drive is scheduled for '
                + testDrive.Scheduled_At__c.format() + ' at ' + testDrive.Dealer__r.Name + '.'
            );
            messages.add(message);
        }

        Messaging.SendEmailResult[] results = Messaging.sendEmail(messages, false);
        List<Test_Drive__c> remindersSent = new List<Test_Drive__c>();
        for (Integer indexValue = 0; indexValue < results.size(); indexValue++) {
            if (results[indexValue].isSuccess()) {
                remindersSent.add(new Test_Drive__c(
                    Id = testDrives[indexValue].Id,
                    Reminder_Sent__c = true
                ));
            }
        }
        if (!remindersSent.isEmpty()) {
            update remindersSent;
        }
    }

    public void finish(Database.BatchableContext context) {
    }
}
