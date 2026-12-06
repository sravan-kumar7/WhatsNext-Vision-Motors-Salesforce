# WhatsNext Vision Motors Salesforce CRM

Salesforce DX source for vehicle catalog management, nearest in-stock dealer
assignment, test-drive reminders, and automated vehicle-order processing.

## Data model

- `Vehicle__c` stores the vehicle catalog and active/list price details.
- `Dealer__c` stores dealer coordinates.
- `Inventory__c` relates a vehicle to a dealer and its available stock.
- `Test_Drive__c` relates a contact and vehicle to a scheduled dealer visit.
- `Vehicle_Order__c` tracks requested quantity and processing status.
- Contacts use `Customer_Latitude__c` and `Customer_Longitude__c` for location.

## Automation

- Test-drive and order triggers assign the nearest dealer with available stock
  using the contact and dealer coordinates.
- The order trigger rejects non-positive quantities. A before-save record
  triggered Flow initializes new orders as Pending with the current date.
- `VehicleOrderProcessingBatch` locks matching inventory rows, confirms orders
  that can be fulfilled, rejects orders that cannot, and decrements stock.
- `TestDriveReminderBatch` emails contacts about scheduled test drives in the
  next 24 hours and marks a reminder sent only after Salesforce accepts it.
- Schedule `VehicleOrderScheduler` to process pending orders and
  `TestDriveReminderScheduler` to send reminders. For example, schedule them
  from Execute Anonymous with `System.schedule('Process vehicle orders',
  '0 0 * * * ?', new VehicleOrderScheduler())` and
  `System.schedule('Test drive reminders', '0 0 * * * ?', new
  TestDriveReminderScheduler())`.

## Deploy and test

Deploy `force-app` to an authorized org with the Salesforce CLI:

```sh
sf project deploy start --source-dir force-app
sf apex run test --tests AutomotiveCrmTest --result-format human --wait 10
```

Set contact coordinates, dealer coordinates, and inventory quantities before
creating test drives or orders. The CRM uses great-circle distance and only
considers dealers with positive stock for automatic assignment.