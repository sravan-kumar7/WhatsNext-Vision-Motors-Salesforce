public with sharing class VehicleOrderScheduler implements Schedulable {
    public void execute(SchedulableContext context) {
        Database.executeBatch(new VehicleOrderProcessingBatch(), 100);
    }
}
