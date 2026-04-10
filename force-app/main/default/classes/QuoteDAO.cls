public with sharing class QuoteDAO {

    public static Quote__c getRecordById(Id quoteId) {
        return [
            SELECT Id, Name, Account__c, Description__c, Discount__c, End_Date__c, 
                   Margin__c, Quote_Name__c, Start_Date__c, Status__c, SubTotal__c, 
                   Time_Period__c, Total__c, Valid_Until__c, Account__r.Name, 
                   CreatedBy.Name, CreatedDate, CreatedById
            FROM Quote__c 
            WHERE Id = :quoteId 
            LIMIT 1
        ];
    }

    public static List<QuoteLineItem__c> getLineItemsByQuoteId(Id quoteId) {
        return [
            SELECT Id, Name, Quote__c, Quantity__c, Unit_Price__c, Unit_Cost__c, Total__c, 
                   Discount__c, Margin_Percent__c, Phase__c,  
                   Resource_Role__c, Resource_Role__r.Resource_Name__c, 
                   Resource_Role__r.Billing_Unit__c, Resource_Role__r.Cost__c,
                   Inventory__c, Inventory__r.Inventory_Name__c, 
                   Inventory__r.Billing_Unit__c, Inventory__r.Cost__c,
                   Line_Item_Type__c, Duration__c, Description__c, Billing__c,
                   Start_Date__c, End_Date__c, Base_Rate_Price__c, Base_Rate_Cost__c
            FROM QuoteLineItem__c 
            WHERE Quote__c = :quoteId
        ];
    }

    public static List<Quote__c> getAllQuotes() {
        return [
            SELECT Id, Name, Status__c, Total__c, Margin__c, CreatedDate, 
                   Account__r.Name, CreatedBy.Name, Quote_Name__c, Discount__c 
            FROM Quote__c 
            ORDER BY CreatedDate DESC
        ];
    }

    public static void deleteLineItemsByQuoteId(Id quoteId) {
        delete [SELECT Id FROM QuoteLineItem__c WHERE Quote__c = :quoteId];
    }

    public static AggregateResult getAwaitingApprovalMetrics() {
        return [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'In Review'][0];
    }

    public static AggregateResult getLowMarginDraftMetrics() {
        return [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'Draft' AND Margin__c < 15][0];
    }

    public static AggregateResult getDraftPipelineMetrics() {
        return [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'Draft'][0];
    }

    public static AggregateResult getHighMarginDealsMetrics() {
        return [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Margin__c > 35][0];
    }

    public static AggregateResult getWonThisMonthMetrics() {
        return [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'Closed Won' AND CreatedDate = THIS_MONTH][0];
    }

    public static List<Quote__c> getRecentQuotes(Integer lim) {
        return [
            SELECT Id, Name, Status__c, Total__c, LastModifiedDate 
            FROM Quote__c 
            ORDER BY LastModifiedDate DESC 
            LIMIT :lim
        ];
    }
}