public with sharing class QuoteService {
    
    @AuraEnabled
    public static Id cloneQuote(Id quoteId, String newAccountId) {
        // 1. Fetch original Quote
        Quote__c originalQuote = QuoteDAO.getRecordById(quoteId);

        // 2. Prepare cloned Quote
        Quote__c clonedQuote = originalQuote.clone(false, true, false, false);
        if (String.isNotBlank(newAccountId)) {
            clonedQuote.Account__c = (Id)newAccountId;
        }
        
        // Reset Status to Draft for the clone
        clonedQuote.Status__c = 'Draft';
        BaseDAO.doInsert(clonedQuote);

        // 3. Clone Quote Line Items
        List<QuoteLineItem__c> originalItems = QuoteDAO.getLineItemsByQuoteId(quoteId);

        if (!originalItems.isEmpty()) {
            List<QuoteLineItem__c> clonedItems = new List<QuoteLineItem__c>();
            for (QuoteLineItem__c item : originalItems) {
                QuoteLineItem__c clonedItem = item.clone(false, true, false, false);
                clonedItem.Quote__c = clonedQuote.Id;
                clonedItems.add(clonedItem);
            }
            BaseDAO.doInsert(clonedItems);
        }

        return clonedQuote.Id;
    }

    @AuraEnabled
    public static Id createQuote(String quoteJson) {
        Quote__c quote = (Quote__c) JSON.deserialize(quoteJson, Quote__c.class);
        return BaseDAO.doInsert(quote);
    }

    // ─── Billing Hours Defaults ────────────────────────────────────────────────
    public static Map<String, Integer> billingHoursMap = new Map<String, Integer>{
        'Hour'    => 1,
        'Hours'   => 1,
        'Day'     => 8,
        'Days'    => 8,
        'Week'    => 40,
        'Weeks'   => 40,
        'Month'   => 160,
        'Months'  => 160,
        'Quater'  => 480,
        'Quaters' => 480,
        'Quarter' => 480,
        'Quarters'=> 480
    };

    @AuraEnabled
    public static Id createQuoteWithLines(String requestJson) {

        // 🔹 Deserialize JSON
        Map<String, Object> req = (Map<String, Object>) JSON.deserializeUntyped(requestJson);

        Map<String, Object> quoteMap = (Map<String, Object>) req.get('quote');
        List<Object> lineList = (List<Object>) req.get('lineItems');

        // 🔹 Convert to SObject
        Quote__c quote = (Quote__c) JSON.deserialize(JSON.serialize(quoteMap), Quote__c.class);

        if (quote.Account__c == null) {
            throw new AuraHandledException('Account is required');
        }

        if (quote.Account__c == null) {
            throw new AuraHandledException('Account is required');
        }

        // 🔹 Upsert Quote
        if (quote.Id != null) {
            BaseDAO.doUpdate(quote);
            // Clear existing lines to prevent duplicates
            QuoteDAO.deleteLineItemsByQuoteId(quote.Id);
        } else {
            BaseDAO.doInsert(quote);
        }

        Decimal grossSubTotal = 0;
        Decimal netLineTotal = 0;
        Decimal totalCost = 0;
        List<QuoteLineItem__c> linesToInsert = new List<QuoteLineItem__c>();

        for (Object obj : lineList) {

            Map<String, Object> lineMap = (Map<String, Object>) obj;

            QuoteLineItem__c line =
                (QuoteLineItem__c) JSON.deserialize(JSON.serialize(lineMap), QuoteLineItem__c.class);

            line.Quote__c = quote.Id;

            Decimal qty = line.Quantity__c != null ? line.Quantity__c : 1;
            Decimal price = line.Unit_Price__c != null ? line.Unit_Price__c : 0;
            Decimal cost = line.Unit_Cost__c != null ? line.Unit_Cost__c : 0;
            Decimal duration = line.Duration__c != null ? line.Duration__c : 1;
            String billingUnit = line.Billing__c != null ? line.Billing__c : '';

            // ─── Price & Cost Calculation ────────────────────────────────────────────
            // Resource Roles: Scaling by Billing Period (e.g. Monthly = 160 hrs)
            // Use Base values (hourly) for calculation to avoid double-multiplication
            Decimal baseRate = lineMap.get('Base_Rate_Price__c') != null ? Decimal.valueOf(String.valueOf(lineMap.get('Base_Rate_Price__c'))) : price;
            Decimal baseCost = lineMap.get('Base_Rate_Cost__c') != null ? Decimal.valueOf(String.valueOf(lineMap.get('Base_Rate_Cost__c'))) : cost;

            Decimal effectiveUnitPrice = baseRate;
            Decimal effectiveUnitCost = baseCost;
            
            if (line.Line_Item_Type__c == 'Resource Role' && billingHoursMap.containsKey(billingUnit)) {
                Integer hoursPerPeriod = billingHoursMap.get(billingUnit);
                effectiveUnitPrice = baseRate * hoursPerPeriod;
                effectiveUnitCost = baseCost * hoursPerPeriod;
            }

            // Ensure line item fields store the effective (period-based) values
            line.Unit_Price__c = effectiveUnitPrice;
            line.Unit_Cost__c  = effectiveUnitCost;
            line.Base_Rate_Price__c = baseRate;
            line.Base_Rate_Cost__c = baseCost;
            
            // 🔥 Total with duration and discount
            Decimal discountPercent = line.Discount__c != null ? line.Discount__c : 0;
            // DURATIONS only impact price/cost for Resource Roles
            Decimal calcDuration = (line.Line_Item_Type__c == 'Resource Role') ? duration : 1;
            
            line.Total__c = (qty * calcDuration * effectiveUnitPrice) * (1 - (discountPercent / 100));
            
            // Phase assignment
            if (String.isBlank(line.Phase__c)) {
                line.Phase__c = 'Default';
            }

            // 🔥 Line-level Margin %
            if (effectiveUnitPrice > 0) {
                Decimal mp = ((effectiveUnitPrice - effectiveUnitCost) / effectiveUnitPrice) * 100;
                // Safely clamp margin percentage to avoid org numeric field length overflow (3,2) limit exceptions
                if (mp > 999.99) mp = 999.99;
                if (mp < -999.99) mp = -999.99;
                line.Margin_Percent__c = mp;
            }

            // 🔥 Accumulate Quote totals correctly
            grossSubTotal += (qty * calcDuration * effectiveUnitPrice);
            netLineTotal  += line.Total__c;
            totalCost     += (qty * calcDuration * effectiveUnitCost);
            
            linesToInsert.add(line);
        }

        BaseDAO.doInsert(linesToInsert);

        // 🔥 Quote totals — discount is already baked into each line's Total__c
        // Store the EFFECTIVE DISCOUNT % across all line items
        Decimal effectiveDiscountPercent = 0;
        if (grossSubTotal > 0) {
            effectiveDiscountPercent = ((grossSubTotal - netLineTotal) / grossSubTotal * 100).setScale(2, System.RoundingMode.HALF_UP);
        }

        // Store the NET MARGIN % across the whole quote    
        Decimal marginPercent = (netLineTotal > 0)
            ? ((netLineTotal - totalCost) / netLineTotal) * 100
            : 0;

        quote.SubTotal__c = grossSubTotal;
        quote.Total__c = netLineTotal;   
        quote.Discount__c = effectiveDiscountPercent; 
        quote.Margin__c = (netLineTotal > 0 ? ((netLineTotal - totalCost) / netLineTotal * 100) : 0).setScale(2, System.RoundingMode.HALF_UP);

        BaseDAO.doUpdate(quote);

        return quote.Id;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getQuoteLineItems(Id quoteId) {
        List<QuoteLineItem__c> items = QuoteDAO.getLineItemsByQuoteId(quoteId);

        List<Map<String, Object>> results = new List<Map<String, Object>>();
        for (QuoteLineItem__c item : items) {
            Map<String, Object> mapItem = new Map<String, Object>();
            mapItem.put('Id', item.Id);
            mapItem.put('Line_Item_Type__c', item.Line_Item_Type__c);
            mapItem.put('Quantity__c', item.Quantity__c);
            mapItem.put('Unit_Price__c', item.Unit_Price__c);
            mapItem.put('Unit_Cost__c', item.Unit_Cost__c);
            mapItem.put('unitPrice', item.Unit_Price__c);
            mapItem.put('totalPrice', item.Total__c);
            mapItem.put('startDate', item.Start_Date__c);
            mapItem.put('endDate', item.End_Date__c);
            mapItem.put('Discount__c', item.Discount__c != null ? item.Discount__c : 0);
            mapItem.put('Duration__c', item.Duration__c != null ? item.Duration__c : 1);
            // Extract or retroactively descale base pricing for legacy records missing the unscaled base variables
            Decimal mappedBaseRate = item.Base_Rate_Price__c;
            Decimal mappedBaseCost = item.Base_Rate_Cost__c;
            String computedBilling = item.Billing__c != null ? item.Billing__c : 
                                     (item.Line_Item_Type__c == 'Resource Role' ? item.Resource_Role__r.Billing_Unit__c : item.Inventory__r.Billing_Unit__c);
            
            if (mappedBaseRate == null) {
                Integer hrs = item.Line_Item_Type__c == 'Resource Role' && billingHoursMap.containsKey(computedBilling) ? billingHoursMap.get(computedBilling) : 1;
                mappedBaseRate = item.Unit_Price__c / hrs;
            }
            if (mappedBaseCost == null) {
                Integer hrs = item.Line_Item_Type__c == 'Resource Role' && billingHoursMap.containsKey(computedBilling) ? billingHoursMap.get(computedBilling) : 1;
                mappedBaseCost = item.Unit_Cost__c / hrs;
            }
            
            if (item.Line_Item_Type__c == 'Resource Role') {
                mapItem.put('id', item.Resource_Role__c);
                mapItem.put('Resource_Role__c', item.Resource_Role__c);
                mapItem.put('name', item.Resource_Role__r.Resource_Name__c);
                mapItem.put('billingUnit', computedBilling);
                mapItem.put('cost', item.Resource_Role__r.Cost__c);
                mapItem.put('icon', 'standard:employee_organization');
                mapItem.put('rate', mappedBaseRate);
                mapItem.put('Base_Rate_Cost__c', mappedBaseCost);
            } else {
                mapItem.put('id', item.Inventory__c);
                mapItem.put('Inventory__c', item.Inventory__c);
                mapItem.put('name', item.Inventory__r.Inventory_Name__c);
                mapItem.put('billingUnit', computedBilling);
                mapItem.put('cost', item.Inventory__r.Cost__c);
                mapItem.put('icon', item.Line_Item_Type__c == 'Product' ? 'standard:product' : 'standard:service_contract');
                mapItem.put('rate', mappedBaseRate);
                mapItem.put('Base_Rate_Cost__c', mappedBaseCost);
            }
            mapItem.put('Phase__c', item.Phase__c != null ? item.Phase__c : 'Default');
            mapItem.put('phase', item.Phase__c != null ? item.Phase__c : 'Default');
            results.add(mapItem);
        }
        return results;
    }

    public static void deleteQuote(Id quoteId) {
        BaseDAO.doDelete(new Quote__c(Id = quoteId));
    }

    @AuraEnabled
    public static Quote__c getQuoteDetails(Id quoteId) {
        return QuoteDAO.getRecordById(quoteId);
    }

    @AuraEnabled
    public static void generateQuotePDF(Id quoteId, String notes) {
        // 1. Fetch Quote Details for Metadata & Naming
        Quote__c q = QuoteDAO.getRecordById(quoteId);

        // 2. Determine Version Number
        Integer versionNumber = DocumentDAO.getLinkCountByEntityId(quoteId) + 1;

        // 3. Prepare Page & Render PDF
        PageReference pdfPage = Page.QuotePDF;
        pdfPage.getParameters().put('id', quoteId);
        
        Blob pdfBlob;
        if (Test.isRunningTest()) {
            pdfBlob = Blob.valueOf('Test PDF Content');
        } else {
            pdfBlob = pdfPage.getContentAsPDF();
        }
        
        String fileName = 'Quote_' + q.Name + '_v' + versionNumber + '.pdf';
        
        // 4. Prepare Metadata JSON
        Map<String, Object> metadata = new Map<String, Object>{
            'version' => versionNumber,
            'total' => q.Total__c,
            'margin' => q.Margin__c,
            'notes' => String.isNotBlank(notes) ? notes : 'No notes provided',
            'createdDate' => System.now()
        };
        
        // 5. Save as ContentVersion
        ContentVersion cv = new ContentVersion();
        cv.Title = fileName;
        cv.PathOnClient = fileName;
        cv.VersionData = pdfBlob;
        cv.Description = JSON.serialize(metadata);
        cv.IsMajorVersion = true;
        BaseDAO.doInsert(cv);
        
        // 6. Link to Quote
        Id conDocId = DocumentDAO.getContentDocumentIdByVersionId(cv.Id);
        
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = conDocId;
        cdl.LinkedEntityId = quoteId;
        cdl.ShareType = 'V';
        cdl.Visibility = 'AllUsers';
        BaseDAO.doInsert(cdl);
    }

    @AuraEnabled
    public static void deleteQuoteDocument(Id documentId) {
        BaseDAO.doDelete(new ContentDocument(Id = documentId));
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getGeneratedPDFs(Id quoteId) {
        List<ContentDocumentLink> links = DocumentDAO.getLinksByLinkedEntityId(quoteId);
        
        List<Map<String, Object>> files = new List<Map<String, Object>>();
        for (ContentDocumentLink link : links) {
            Map<String, Object> file = new Map<String, Object>();
            file.put('id', link.ContentDocumentId);
            file.put('versionId', link.ContentDocument.LatestPublishedVersionId);
            file.put('title', link.ContentDocument.Title);
            file.put('createdBy', link.ContentDocument.CreatedBy.Name);
            file.put('createdDate', link.ContentDocument.CreatedDate);
            
            // Default Values
            file.put('version', 0);
            file.put('notes', '');
            file.put('total', 0);
            file.put('margin', 0);

            // Parse Metadata if available
            String descFieldValue = link.ContentDocument.LatestPublishedVersion.Description;
            if (String.isNotBlank(descFieldValue) && descFieldValue.startsWith('{')) {
                try {
                    Map<String, Object> meta = (Map<String, Object>) JSON.deserializeUntyped(descFieldValue);
                    file.put('version', meta.get('version'));
                    file.put('notes', meta.get('notes'));
                    file.put('total', meta.get('total'));
                    file.put('margin', meta.get('margin'));
                } catch(Exception e) {
                    // Fallback to title parsing or empty if JSON fails
                }
            }
            
            file.put('downloadUrl', '/sfc/servlet.shepherd/document/download/' + link.ContentDocumentId);
            files.add(file);
        }
        return files;
    }

    @AuraEnabled(cacheable=true)
    public static List<Contact> getQuoteContacts(Id quoteId) {
        Quote__c q = QuoteDAO.getRecordById(quoteId);
        if (q.Account__c == null) return new List<Contact>();
        
        return AccountDAO.getContactsByAccountId(q.Account__c);
    }


    @AuraEnabled
    public static void sendQuoteEmail(Id contentVersionId, Id quoteId, List<Id> contactIds, String manualEmails, String subject, String body) {
        // 1. Fetch File Content
        ContentVersion cv = DocumentDAO.getVersionById(contentVersionId);

        // 2. Consolidate ALL Recipients (to avoid SINGLE_EMAIL_LIMIT_EXCEEDED)
        Set<String> allRecipientEmails = new Set<String>();

        // 2a. Add Contact-based Recipient emails
        if (contactIds != null && !contactIds.isEmpty()) {
            for (Contact c : [SELECT Email FROM Contact WHERE Id IN :contactIds]) {
                if (String.isNotBlank(c.Email)) allRecipientEmails.add(c.Email);
            }
        }

        // 2b. Add Additional Manual Recipient emails
        if (String.isNotBlank(manualEmails)) {
            for (String email : manualEmails.split('[,;\\s]+')) {
                if (String.isNotBlank(email.trim())) allRecipientEmails.add(email.trim());
            }
        }

        if (allRecipientEmails.isEmpty()) {
            throw new AuraHandledException('No recipients selected');
        }

        // 3. Create Consolidate Email (1 dispatch = 1 limit unit)
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        
        // Use BCC for privacy and To for the sender/generic placeholder
        mail.setBccAddresses(new List<String>(allRecipientEmails));
        mail.setToAddresses(new List<String>{ UserInfo.getUserEmail() }); // Send to self so "To" is not empty
        mail.setSaveAsActivity(true); 
        mail.setWhatId(quoteId); 
        
        setupEmailTemplate(mail, subject, body, cv);

        // 4. Send and Check Results
        List<Messaging.SendEmailResult> results = Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
        for (Messaging.SendEmailResult res : results) {
            if (!res.isSuccess()) {
                throw new AuraHandledException('Email Dispatch Failed: ' + res.getErrors()[0].getMessage());
            }
        }
    }

    private static void setupEmailTemplate(Messaging.SingleEmailMessage mail, String subject, String body, ContentVersion cv) {
        mail.setSenderDisplayName('Provus CPQ Support');
        mail.setReplyTo(UserInfo.getUserEmail());
        mail.setUseSignature(false);
        mail.setSubject(String.isNotBlank(subject) ? subject : 'Quote Proposal: ' + cv.Title);
        mail.setPlainTextBody(String.isNotBlank(body) ? body : 'Please find the attached quote proposal.');

        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName(cv.PathOnClient);
        attachment.setBody(cv.VersionData);
        attachment.setContentType('application/pdf');
        
        mail.setFileAttachments(new List<Messaging.EmailFileAttachment>{attachment});
    }

    public static List<Quote__c> getDraftQuotes() {
        return QuoteDAO.getAllQuotes();
    }
}