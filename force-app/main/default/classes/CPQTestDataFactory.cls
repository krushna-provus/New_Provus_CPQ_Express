/**
 * This class contains unit tests for validating the behavior of Apex classes
 * and triggers.
 *
 * Unit tests are class methods that verify whether a particular piece
 * of code is working properly. Unit test methods take no arguments,
 * commit no data to the database, and are flagged with the testMethod
 * keyword in the method definition.
 *
 * All test methods in an org are executed whenever Apex code is deployed
 * to a production org to confirm correctness, ensure code
 * coverage, and prevent regressions. All Apex classes are
 * required to have at least 75% code coverage in order to be deployed
 * to a production org. In addition, all triggers must have some code coverage.
 * 
 * The @isTest class annotation indicates this class only contains test
 * methods. Classes defined with the @isTest annotation do not count against
 * the org size limit for all Apex scripts.
 *
 * See the Apex Language Reference for more information about Testing and Code Coverage.
 */
@IsTest
public class CPQTestDataFactory {
    
    public static Account createAccount(String name, Boolean doInsert) {
        Account acc = new Account(Name = name);
        if (doInsert) insert acc;
        return acc;
    }

    public static Inventory__c createInventory(String name, String type, Decimal price, Decimal cost, String billingUnit, Boolean doInsert) {
        Inventory__c inv = new Inventory__c(
            Inventory_Name__c = name,
            Type__c = type,
            Price__c = price,
            Cost__c = cost,
            Billing_Unit__c = 'Each' 
        );
        if (doInsert) insert inv;
        return inv;
    }

    public static Resource_Role__c createResourceRole(String name, Decimal price, Decimal cost, String billingUnit, Boolean doInsert) {
        Resource_Role__c rr = new Resource_Role__c(
            Resource_Name__c = name,
            Price__c = price,
            Cost__c = cost,
            Billing_Unit__c = billingUnit
        );
        if (doInsert) insert rr;
        return rr;
    }

    public static Quote__c createQuote(Id accountId, String name, Boolean doInsert) {
        Quote__c q = new Quote__c(
            Account__c = accountId,
            Quote_Name__c = name,
            Status__c = 'Draft',
            Start_Date__c = System.today(),
            End_Date__c = System.today().addMonths(1)
        );
        if (doInsert) insert q;
        return q;
    }

    public static QuoteLineItem__c createQuoteLineItem(Id quoteId, String type, Decimal qty, Boolean doInsert) {
        QuoteLineItem__c qli = new QuoteLineItem__c(
            Quote__c = quoteId,
            Line_Item_Type__c = type,
            Quantity__c = qty,
            Unit_Price__c = 100,
            Unit_Cost__c = 50,
            Duration__c = 1
        );
        if (doInsert) insert qli;
        return qli;
    }

    public static List<QuoteLineItem__c> createMixedLineItems(Id quoteId, Integer count) {
        List<QuoteLineItem__c> lines = new List<QuoteLineItem__c>();
        for (Integer i = 0; i < count; i++) {
            lines.add(new QuoteLineItem__c(
                Quote__c = quoteId,
                Quantity__c = 1,
                Unit_Price__c = 100,
                Unit_Cost__c = 80,
                Line_Item_Type__c = (Math.mod(i, 2) == 0 ? 'Resource Role' : 'Product'),
                Duration__c = 1
            ));
        }
        return lines;
    }
}
