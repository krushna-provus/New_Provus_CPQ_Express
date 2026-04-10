public with sharing class QuoteController {

    @AuraEnabled
    public static Id createQuote(String quoteJson) {
        return QuoteService.createQuote(quoteJson);
    }

    @AuraEnabled
    public static Id createQuoteWithLines(String requestJson) {
        return QuoteService.createQuoteWithLines(requestJson);
    }

    @AuraEnabled(cacheable=true)
    public static List<Quote__c> getDraftQuotes() {
        return QuoteService.getDraftQuotes();
    }

    @AuraEnabled
    public static void deleteQuote(Id quoteId) {
        QuoteService.deleteQuote(quoteId);
    }

    @AuraEnabled
    public static Id cloneQuote(Id quoteId, String newAccountId) {
        return QuoteService.cloneQuote(quoteId, newAccountId);
    }

    @AuraEnabled
    public static List<Map<String, Object>> getQuoteLineItems(Id quoteId) {
        return QuoteService.getQuoteLineItems(quoteId);
    }

    @AuraEnabled
    public static Quote__c getQuoteDetails(Id quoteId) {
        return QuoteService.getQuoteDetails(quoteId);
    }

    @AuraEnabled
    public static void generateQuotePDF(Id quoteId, String notes) {
        QuoteService.generateQuotePDF(quoteId, notes);
    }

    @AuraEnabled
    public static void deleteQuoteDocument(Id documentId) {
        QuoteService.deleteQuoteDocument(documentId);
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getGeneratedPDFs(Id quoteId) {
        return QuoteService.getGeneratedPDFs(quoteId);
    }

    @AuraEnabled(cacheable=true)
    public static List<Contact> getQuoteContacts(Id quoteId) {
        return QuoteService.getQuoteContacts(quoteId);
    }

    @AuraEnabled
    public static void sendQuoteEmail(Id contentVersionId, Id quoteId, List<Id> contactIds, String manualEmails, String subject, String body) {
        QuoteService.sendQuoteEmail(contentVersionId, quoteId, contactIds, manualEmails, subject, body);
    }
}