@IsTest
private class AutomotiveCrmTest {
    @TestSetup
    static void createTestData() {
        Contact customer = new Contact(
            LastName = 'Customer',
            Email = 'customer@example.com',
            Customer_Latitude__c = 0,
            Customer_Longitude__c = 0
        );
        insert customer;

        Vehicle__c vehicle = new Vehicle__c(Name = 'Vision Sedan', Active__c = true);
        insert vehicle;
        Dealer__c nearDealer = new Dealer__c(
            Name = 'Near Dealer',
            Latitude__c = 0.1,
            Longitude__c = 0
        );
        Dealer__c farDealer = new Dealer__c(
            Name = 'Far Dealer',
            Latitude__c = 1,
            Longitude__c = 0
        );
        insert new List<Dealer__c>{ nearDealer, farDealer };
        insert new List<Inventory__c>{
            new Inventory__c(
                Vehicle__c = vehicle.Id,
                Dealer__c = nearDealer.Id,
                Quantity_Available__c = 3
            ),
            new Inventory__c(
                Vehicle__c = vehicle.Id,
                Dealer__c = farDealer.Id,
                Quantity_Available__c = 5
            )
        };
    }

    @IsTest
    static void assignsTestDriveToNearestStockedDealer() {
        Contact customer = [SELECT Id FROM Contact LIMIT 1];
        Vehicle__c vehicle = [SELECT Id FROM Vehicle__c LIMIT 1];
        Dealer__c nearDealer = [SELECT Id FROM Dealer__c WHERE Name = 'Near Dealer' LIMIT 1];

        Test_Drive__c testDrive = new Test_Drive__c(
            Contact__c = customer.Id,
            Vehicle__c = vehicle.Id,
            Scheduled_At__c = System.now().addDays(1)
        );
        insert testDrive;

        System.assertEquals(nearDealer.Id, testDrive.Dealer__c);
    }

    @IsTest
    static void batchConfirmsAndRejectsOrdersAgainstAvailableStock() {
        Contact customer = [SELECT Id FROM Contact LIMIT 1];
        Vehicle__c vehicle = [SELECT Id FROM Vehicle__c LIMIT 1];
        Dealer__c nearDealer = [SELECT Id FROM Dealer__c WHERE Name = 'Near Dealer' LIMIT 1];
        insert new List<Vehicle_Order__c>{
            new Vehicle_Order__c(
                Contact__c = customer.Id,
                Vehicle__c = vehicle.Id,
                Dealer__c = nearDealer.Id,
                Quantity__c = 2
            ),
            new Vehicle_Order__c(
                Contact__c = customer.Id,
                Vehicle__c = vehicle.Id,
                Dealer__c = nearDealer.Id,
                Quantity__c = 2
            )
        };

        Test.startTest();
        Database.executeBatch(new VehicleOrderProcessingBatch(), 100);
        Test.stopTest();

        Map<String, Integer> statusCounts = new Map<String, Integer>();
        for (AggregateResult result : [
            SELECT Status__c statusValue, COUNT(Id) recordCount
            FROM Vehicle_Order__c
            GROUP BY Status__c
        ]) {
            statusCounts.put(
                (String) result.get('statusValue'),
                (Integer) result.get('recordCount')
            );
        }
        System.assertEquals(1, statusCounts.get('Confirmed'));
        System.assertEquals(1, statusCounts.get('Rejected'));

        Inventory__c remaining = [
            SELECT Quantity_Available__c
            FROM Inventory__c
            WHERE Dealer__c = :nearDealer.Id
            LIMIT 1
        ];
        System.assertEquals(1, remaining.Quantity_Available__c);
    }

    @IsTest
    static void rejectsNonPositiveOrderQuantity() {
        Contact customer = [SELECT Id FROM Contact LIMIT 1];
        Vehicle__c vehicle = [SELECT Id FROM Vehicle__c LIMIT 1];
        Dealer__c nearDealer = [SELECT Id FROM Dealer__c WHERE Name = 'Near Dealer' LIMIT 1];

        Database.SaveResult result = Database.insert(new Vehicle_Order__c(
            Contact__c = customer.Id,
            Vehicle__c = vehicle.Id,
            Dealer__c = nearDealer.Id,
            Quantity__c = 0
        ), false);

        System.assertEquals(false, result.isSuccess());
        System.assert(result.getErrors()[0].getMessage().contains('greater than zero'));
    }

    @IsTest
    static void reminderBatchMarksSuccessfullyEmailedTestDrive() {
        Contact customer = [SELECT Id FROM Contact LIMIT 1];
        Vehicle__c vehicle = [SELECT Id FROM Vehicle__c LIMIT 1];
        Dealer__c nearDealer = [SELECT Id FROM Dealer__c WHERE Name = 'Near Dealer' LIMIT 1];
        Test_Drive__c testDrive = new Test_Drive__c(
            Contact__c = customer.Id,
            Vehicle__c = vehicle.Id,
            Dealer__c = nearDealer.Id,
            Scheduled_At__c = System.now().addHours(2)
        );
        insert testDrive;

        Test.startTest();
        Database.executeBatch(new TestDriveReminderBatch(), 10);
        Test.stopTest();

        testDrive = [
            SELECT Reminder_Sent__c
            FROM Test_Drive__c
            WHERE Id = :testDrive.Id
        ];
        System.assertEquals(true, testDrive.Reminder_Sent__c);
    }
}
