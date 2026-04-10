public with sharing class ApprovalController {

    @AuraEnabled
    public static void submitForApproval(Id quoteId, String comments) {
        ApprovalService.submitForApproval(quoteId, comments);
    }

    @AuraEnabled
    public static void approveQuote(Id quoteId, String comments) {
        ApprovalService.approveQuote(quoteId, comments);
    }

    @AuraEnabled
    public static void rejectQuote(Id quoteId, String comments) {
        ApprovalService.rejectQuote(quoteId, comments);
    }

    @AuraEnabled
    public static void recallQuote(Id quoteId, String comments) {
        ApprovalService.recallQuote(quoteId, comments);
    }

    @AuraEnabled
    public static List<Map<String, Object>> getApprovalHistory(Id quoteId) {
        return ApprovalService.getApprovalHistory(quoteId);
    }
}
