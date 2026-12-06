public with sharing class TestDriveReminderScheduler implements Schedulable {
    public void execute(SchedulableContext context) {
        Database.executeBatch(new TestDriveReminderBatch(), 10);
    }
}
