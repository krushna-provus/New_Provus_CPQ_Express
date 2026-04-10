public with sharing class QuotePDFController {
    
    public Quote__c quote { get; private set; }
    public List<PhaseWrapper> phases { get; private set; }
    public String currentDateTime { get; private set; }
    public Decimal effectiveDiscountPercent { get; private set; }

    public QuotePDFController() {
        Id quoteId = ApexPages.currentPage().getParameters().get('id');
        if (quoteId != null) {
            loadQuoteData(quoteId);
        }
        currentDateTime = System.now().format('MMMM d, yyyy h:mm a');
    }

    private void loadQuoteData(Id quoteId) {
        // 1. Load Quote Details
        this.quote = [
            SELECT Name, Quote_Name__c, Account__r.Name, 
                   Status__c, Start_Date__c, End_Date__c, Time_Period__c, 
                   Discount__c, SubTotal__c, Total__c, Margin__c, Description__c
            FROM Quote__c 
            WHERE Id = :quoteId 
            LIMIT 1
        ];
        
        // Calculate Effective Discount %
        if (this.quote.SubTotal__c > 0) {
            this.effectiveDiscountPercent = ((this.quote.SubTotal__c - this.quote.Total__c) / this.quote.SubTotal__c) * 100;
        } else {
            this.effectiveDiscountPercent = 0;
        }

        // 2. Load Itemized Data Grouped by Phase
        List<QuoteLineItem__c> items = [
            SELECT Name, Line_Item_Type__c, Quantity__c, Unit_Price__c, 
                   Total__c, Phase__c, Billing__c, Discount__c,
                   Resource_Role__r.Resource_Name__c,
                   Inventory__r.Inventory_Name__c
            FROM QuoteLineItem__c 
            WHERE Quote__c = :quoteId
            ORDER BY Phase__c ASC, Name ASC
        ];

        // Grouping logic
        Map<String, List<QuoteLineItem__c>> phaseMap = new Map<String, List<QuoteLineItem__c>>();
        for (QuoteLineItem__c item : items) {
            String phaseName = String.isNotBlank(item.Phase__c) ? item.Phase__c : 'Default';
            if (!phaseMap.containsKey(phaseName)) {
                phaseMap.put(phaseName, new List<QuoteLineItem__c>());
            }
            phaseMap.get(phaseName).add(item);
        }

        // Convert Map to List of Wrappers for VF iteration
        this.phases = new List<PhaseWrapper>();
        for (String phaseName : phaseMap.keySet()) {
            this.phases.add(new PhaseWrapper(phaseName, phaseMap.get(phaseName)));
        }
    }

    public class PhaseWrapper {
        public String name { get; set; }
        public List<QuoteLineItem__c> items { get; set; }
        public Decimal total { get; set; }

        public PhaseWrapper(String n, List<QuoteLineItem__c> qlis) {
            this.name = n;
            this.items = qlis;
            this.total = 0;
            for (QuoteLineItem__c item : qlis) {
                this.total += (item.Total__c != null ? item.Total__c : 0);
            }
        }
    }
}
