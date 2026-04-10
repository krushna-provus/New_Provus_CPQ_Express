public with sharing class DashboardController {
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getDashboardMetrics() {
        Map<String, Object> metrics = new Map<String, Object>();
        
        // 1. Awaiting Approval (In Review)
        AggregateResult[] awaiting = [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'In Review'];
        metrics.put('awaitingApprovalCount', awaiting[0].get('cnt'));
        metrics.put('pendingAmount', formatCurrency((Decimal)awaiting[0].get('amt')) + ' pending');

        // 2. Low Margin Drafts (Draft & Margin < 15)
        AggregateResult[] lowMargin = [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'Draft' AND Margin__c < 15];
        metrics.put('lowMarginDraftsCount', lowMargin[0].get('cnt'));
        metrics.put('lowMarginAmount', formatCurrency((Decimal)lowMargin[0].get('amt')) + ' at risk');

        // 3. Draft Pipeline (Draft)
        AggregateResult[] draft = [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'Draft'];
        metrics.put('draftPipelineCount', draft[0].get('cnt'));
        metrics.put('draftAmount', formatCurrency((Decimal)draft[0].get('amt')) + ' potential');

        // 4. High Margin Deals (Margin > 35)
        AggregateResult[] highMargin = [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Margin__c > 35];
        metrics.put('highMarginDealsCount', highMargin[0].get('cnt'));
        metrics.put('highMarginAmount', formatCurrency((Decimal)highMargin[0].get('amt')) + ' ultra deals');

        // 5. Won This Month (Closed Won & THIS_MONTH)
        AggregateResult[] won = [SELECT Count(Id) cnt, Sum(Total__c) amt FROM Quote__c WHERE Status__c = 'Closed Won' AND CreatedDate = THIS_MONTH];
        metrics.put('wonThisMonthCount', won[0].get('cnt'));
        metrics.put('wonAmount', formatCurrency((Decimal)won[0].get('amt')) + ' closed won');
        
        return metrics;
    }

    private static String formatCurrency(Decimal amt) {
        if (amt == null) return '₹0';
        return '₹' + amt.setScale(0).format();
    }

    @AuraEnabled(cacheable=true)
    public static List<Quote__c> getRecentQuotes() {
        return [
            SELECT Id, Name, Status__c, Total__c, LastModifiedDate 
            FROM Quote__c 
            ORDER BY LastModifiedDate DESC 
            LIMIT 20
        ];
    }
}
