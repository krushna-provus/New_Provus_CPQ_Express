public with sharing class ApprovalService {

    // ─── Phase 1 Access Control ───────────────────────────────────────────────
    // System Administrator can perform all approval actions.
    // In Phase 2, swap this for a custom permission or permission set check
    // to support Manager/User role separation.
    private static void assertCanApproveOrReject() {
        // System Admin always has access
        Boolean isSysAdmin = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId() LIMIT 1].Name == 'System Administrator';
        if (isSysAdmin) return;

        // Check for Custom Permission
        if (FeatureManagement.checkPermission('Can_Approve_Quote')) {
            return;
        }

        throw new AuraHandledException(
            'You do not have permission to approve or reject quotes. Please contact your manager.'
        );
    }

    // ─── Submit For Approval ─────────────────────────────────────────────────
    @AuraEnabled
    public static void submitForApproval(Id quoteId, String comments) {
        assertHasLineItems(quoteId);
        Quote__c q = [SELECT Id, Status__c, Name FROM Quote__c WHERE Id = :quoteId LIMIT 1];

        if (q.Status__c != 'Draft' && q.Status__c != 'Rejected') {
            throw new AuraHandledException(
                'Only Draft or Rejected quotes can be submitted for approval. Current status: ' + q.Status__c
            );
        }

        q.Status__c = 'In Review';
        update q;
        createHistoryRecord(quoteId, 'Submitted', comments);
    }

    // ─── Approve Quote ───────────────────────────────────────────────────────
    @AuraEnabled
    public static void approveQuote(Id quoteId, String comments) {
        assertCanApproveOrReject();
        assertHasLineItems(quoteId);

        Quote__c q = [SELECT Id, Status__c FROM Quote__c WHERE Id = :quoteId LIMIT 1];
        List<String> validStatuses = new List<String>{'In Review', 'Draft', 'Rejected'};
        if (!validStatuses.contains(q.Status__c)) {
            throw new AuraHandledException(
                'This quote status cannot be approved. Current status: ' + q.Status__c
            );
        }

        q.Status__c = 'Approved';
        update q;
        createHistoryRecord(quoteId, 'Approved', comments);
    }

    // ─── Reject Quote ────────────────────────────────────────────────────────
    @AuraEnabled
    public static void rejectQuote(Id quoteId, String comments) {
        assertCanApproveOrReject();

        Quote__c q = [SELECT Id, Status__c FROM Quote__c WHERE Id = :quoteId LIMIT 1];
        if (q.Status__c != 'In Review') {
            throw new AuraHandledException(
                'Only quotes In Review can be rejected. Current status: ' + q.Status__c
            );
        }

        q.Status__c = 'Rejected';
        update q;
        createHistoryRecord(quoteId, 'Rejected', comments);
    }

    // ─── Recall Quote ────────────────────────────────────────────────────────
    @AuraEnabled
    public static void recallQuote(Id quoteId, String comments) {
        Quote__c q = [SELECT Id, Status__c FROM Quote__c WHERE Id = :quoteId LIMIT 1];
        if (q.Status__c != 'In Review') {
            throw new AuraHandledException(
                'Only quotes In Review can be recalled. Current status: ' + q.Status__c
            );
        }

        q.Status__c = 'Draft';
        update q;
        createHistoryRecord(quoteId, 'Recalled', comments);
    }

    @AuraEnabled
    public static void closeQuote(Id quoteId, String comments) {
        Quote__c q = [SELECT Id, Status__c FROM Quote__c WHERE Id = :quoteId LIMIT 1];
        q.Status__c = 'Closed Won';
        update q;
        createHistoryRecord(quoteId, 'Closed', comments);
    }

    // ─── Get Approval History ────────────────────────────────────────────────
    @AuraEnabled
    public static List<Map<String, Object>> getApprovalHistory(Id quoteId) {
        List<QuoteApprovalHistory__c> records = [
            SELECT Id, Action__c, Comments__c, ActedByName__c, ActorInitials__c, ActedAt__c
            FROM QuoteApprovalHistory__c
            WHERE Quote__c = :quoteId
            ORDER BY ActedAt__c DESC
        ];

        List<Map<String, Object>> result = new List<Map<String, Object>>();
        for (QuoteApprovalHistory__c r : records) {
            Map<String, Object> entry = new Map<String, Object>();
            entry.put('id', r.Id);
            entry.put('action', r.Action__c);
            entry.put('comments', r.Comments__c);
            entry.put('actedByName', r.ActedByName__c);
            entry.put('initials', r.ActorInitials__c);
            entry.put('actedAt', String.valueOf(r.ActedAt__c));
            entry.put('actionLabel', getActionLabel(r.Action__c));
            entry.put('formattedDate', r.ActedAt__c != null ? r.ActedAt__c.format('MMM d, yyyy, h:mm a') : '');
            result.add(entry);
        }

        return result;
    }

    // ─── Private Helpers ─────────────────────────────────────────────────────
    private static void assertHasLineItems(Id quoteId) {
        Integer count = [SELECT count() FROM QuoteLineItem__c WHERE Quote__c = :quoteId];
        if (count == 0) {
            throw new AuraHandledException('This quote has no line items. You must add at least one item before submitting or approving.');
        }
    }

    private static void createHistoryRecord(Id quoteId, String action, String comments) {
        String fullName = UserInfo.getName();
        String initials = computeInitials(fullName);

        insert new QuoteApprovalHistory__c(
            Quote__c       = quoteId,
            Action__c      = action,
            Comments__c    = String.isNotBlank(comments) ? comments : null,
            ActedByName__c = fullName,
            ActorInitials__c = initials,
            ActedAt__c     = System.now()
        );
    }

    private static String computeInitials(String name) {
        if (String.isBlank(name)) return '?';
        List<String> parts = name.trim().split('\\s+');
        String initials = '';
        for (String part : parts) {
            if (String.isNotBlank(part)) {
                initials += part.substring(0, 1).toUpperCase();
            }
            if (initials.length() >= 2) break;
        }
        return initials;
    }

    private static String getActionLabel(String action) {
        if (action == 'Submitted') return 'submitted for approval';
        if (action == 'Approved')  return 'approved the quote';
        if (action == 'Rejected')  return 'rejected the quote';
        if (action == 'Recalled')  return 'recalled the submission';
        return action != null ? action.toLowerCase() : '';
    }
}
