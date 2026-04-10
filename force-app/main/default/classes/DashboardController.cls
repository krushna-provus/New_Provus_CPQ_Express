public with sharing class DashboardController {
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getDashboardMetrics() {
        Map<String, Object> metrics = new Map<String, Object>();
        
        // 1. Awaiting Approval (In Review)
        AggregateResult awaiting = QuoteDAO.getAwaitingApprovalMetrics();
        metrics.put('awaitingApprovalCount', awaiting.get('cnt'));
        metrics.put('pendingAmount', formatCurrency((Decimal)awaiting.get('amt')) + ' pending');

        // 2. Low Margin Drafts (Draft & Margin < 15)
        AggregateResult lowMargin = QuoteDAO.getLowMarginDraftMetrics();
        metrics.put('lowMarginDraftsCount', lowMargin.get('cnt'));
        metrics.put('lowMarginAmount', formatCurrency((Decimal)lowMargin.get('amt')) + ' at risk');

        // 3. Draft Pipeline (Draft)
        AggregateResult draft = QuoteDAO.getDraftPipelineMetrics();
        metrics.put('draftPipelineCount', draft.get('cnt'));
        metrics.put('draftAmount', formatCurrency((Decimal)draft.get('amt')) + ' potential');

        // 4. High Margin Deals (Margin > 35)
        AggregateResult highMargin = QuoteDAO.getHighMarginDealsMetrics();
        metrics.put('highMarginDealsCount', highMargin.get('cnt'));
        metrics.put('highMarginAmount', formatCurrency((Decimal)highMargin.get('amt')) + ' ultra deals');

        // 5. Won This Month (Closed Won & THIS_MONTH)
        AggregateResult won = QuoteDAO.getWonThisMonthMetrics();
        metrics.put('wonThisMonthCount', won.get('cnt'));
        metrics.put('wonAmount', formatCurrency((Decimal)won.get('amt')) + ' closed won');
        
        return metrics;
    }

    private static String formatCurrency(Decimal amt) {
        if (amt == null) return '₹0';
        return '₹' + amt.setScale(0).format();
    }

    @AuraEnabled(cacheable=true)
    public static List<Quote__c> getRecentQuotes() {
        return QuoteDAO.getRecentQuotes(20);
    }
}
