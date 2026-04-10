public with sharing class InventoryDAO {

    public static Inventory__c getRecordById(Id invId) {
        return [
            SELECT Id, Name, Inventory_Name__c, Type__c, Price__c, Cost__c, Billing_Unit__c 
            FROM Inventory__c 
            WHERE Id = :invId 
            LIMIT 1
        ];
    }

    public static List<Inventory__c> getInventories() {
        return [
            SELECT Id, Name, Inventory_Name__c, Type__c, Price__c, Cost__c, Billing_Unit__c
            FROM Inventory__c
        ];
    }
}