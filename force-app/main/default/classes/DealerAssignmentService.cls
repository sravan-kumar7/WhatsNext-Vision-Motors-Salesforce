public with sharing class DealerAssignmentService {
    private static final Double EARTH_RADIUS_MILES = 3958.8;

    public static void assignToNearestDealer(List<SObject> records) {
        Set<Id> contactIds = new Set<Id>();
        Set<Id> vehicleIds = new Set<Id>();

        for (SObject record : records) {
            if (record.get('Dealer__c') != null) {
                continue;
            }
            Id contactId = (Id) record.get('Contact__c');
            Id vehicleId = (Id) record.get('Vehicle__c');
            if (contactId == null || vehicleId == null) {
                record.addError('A contact and vehicle are required for dealer assignment.');
                continue;
            }
            contactIds.add(contactId);
            vehicleIds.add(vehicleId);
        }

        if (contactIds.isEmpty()) {
            return;
        }

        Map<Id, Contact> contacts = new Map<Id, Contact>([
            SELECT Id, Customer_Latitude__c, Customer_Longitude__c
            FROM Contact
            WHERE Id IN :contactIds
        ]);
        Map<Id, List<Inventory__c>> inventoryByVehicle = new Map<Id, List<Inventory__c>>();
        for (Inventory__c inventory : [
            SELECT Vehicle__c, Dealer__c, Dealer__r.Latitude__c, Dealer__r.Longitude__c
            FROM Inventory__c
            WHERE Vehicle__c IN :vehicleIds
                AND Quantity_Available__c > 0
                AND Dealer__r.Latitude__c != null
                AND Dealer__r.Longitude__c != null
        ]) {
            if (!inventoryByVehicle.containsKey(inventory.Vehicle__c)) {
                inventoryByVehicle.put(inventory.Vehicle__c, new List<Inventory__c>());
            }
            inventoryByVehicle.get(inventory.Vehicle__c).add(inventory);
        }

        for (SObject record : records) {
            if (record.get('Dealer__c') != null) {
                continue;
            }
            Contact contact = contacts.get((Id) record.get('Contact__c'));
            if (contact == null
                || contact.Customer_Latitude__c == null
                || contact.Customer_Longitude__c == null
                || contact.Customer_Latitude__c < -90
                || contact.Customer_Latitude__c > 90
                || contact.Customer_Longitude__c < -180
                || contact.Customer_Longitude__c > 180) {
                record.addError('The contact must have valid latitude and longitude coordinates.');
                continue;
            }

            List<Inventory__c> availableInventory =
                inventoryByVehicle.get((Id) record.get('Vehicle__c'));
            if (availableInventory == null || availableInventory.isEmpty()) {
                record.addError('No dealer has this vehicle in stock.');
                continue;
            }

            Double customerLatitude =
                Double.valueOf(String.valueOf(contact.Customer_Latitude__c)) * Math.PI / 180;
            Double customerLongitude =
                Double.valueOf(String.valueOf(contact.Customer_Longitude__c)) * Math.PI / 180;
            Double nearestDistance;
            Id nearestDealerId;
            for (Inventory__c inventory : availableInventory) {
                if (inventory.Dealer__r.Latitude__c < -90
                    || inventory.Dealer__r.Latitude__c > 90
                    || inventory.Dealer__r.Longitude__c < -180
                    || inventory.Dealer__r.Longitude__c > 180) {
                    continue;
                }
                Double dealerLatitude =
                    Double.valueOf(String.valueOf(inventory.Dealer__r.Latitude__c)) * Math.PI / 180;
                Double dealerLongitude =
                    Double.valueOf(String.valueOf(inventory.Dealer__r.Longitude__c)) * Math.PI / 180;
                Double cosineDistance =
                    Math.sin(customerLatitude) * Math.sin(dealerLatitude)
                    + Math.cos(customerLatitude) * Math.cos(dealerLatitude)
                        * Math.cos(customerLongitude - dealerLongitude);
                cosineDistance = Math.max(-1.0, Math.min(1.0, cosineDistance));
                Double distance = EARTH_RADIUS_MILES * Math.acos(cosineDistance);
                if (nearestDistance == null || distance < nearestDistance) {
                    nearestDistance = distance;
                    nearestDealerId = inventory.Dealer__c;
                }
            }
            if (nearestDealerId == null) {
                record.addError('No dealer has valid coordinates for this vehicle.');
                continue;
            }
            record.put('Dealer__c', nearestDealerId);
        }
    }
}
