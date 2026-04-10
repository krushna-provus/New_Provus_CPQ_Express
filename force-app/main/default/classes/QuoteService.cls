public with sharing class QuoteService {
    
    @AuraEnabled
    public static Id cloneQuote(Id quoteId, String newAccountId) {
        // 1. Fetch original Quote
        Quote__c originalQuote = [
            SELECT Account__c, Description__c, Discount__c, End_Date__c, 
                   Margin__c, Quote_Name__c, 
                   Start_Date__c, Status__c, SubTotal__c, 
                   Time_Period__c, Total__c, Valid_Until__c
            FROM Quote__c 
            WHERE Id = :quoteId 
            LIMIT 1
        ];

        // 2. Prepare cloned Quote
        Quote__c clonedQuote = originalQuote.clone(false, true, false, false);
        if (String.isNotBlank(newAccountId)) {
            clonedQuote.Account__c = (Id)newAccountId;
        }
        
        // Reset Status to Draft for the clone
        clonedQuote.Status__c = 'Draft';
        insert clonedQuote;

        // 3. Clone Quote Line Items
        List<QuoteLineItem__c> originalItems = [
            SELECT Description__c, Quantity__c, Unit_Price__c, Unit_Cost__c, Total__c, Margin_Percent__c
            FROM QuoteLineItem__c 
            WHERE Quote__c = :quoteId
        ];

        if (!originalItems.isEmpty()) {
            List<QuoteLineItem__c> clonedItems = new List<QuoteLineItem__c>();
            for (QuoteLineItem__c item : originalItems) {
                QuoteLineItem__c clonedItem = item.clone(false, true, false, false);
                clonedItem.Quote__c = clonedQuote.Id;
                clonedItems.add(clonedItem);
            }
            insert clonedItems;
        }

        return clonedQuote.Id;
    }

    @AuraEnabled
    public static Id createQuote(String quoteJson) {
        Quote__c quote = (Quote__c) JSON.deserialize(quoteJson, Quote__c.class);
        
        insert quote;
        return quote.Id;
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
            update quote;
            // Clear existing lines to prevent duplicates since workbench sends all items
            delete [SELECT Id FROM QuoteLineItem__c WHERE Quote__c = :quote.Id];
        } else {
            insert quote;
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

        insert linesToInsert;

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

        update quote;

        return quote.Id;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getQuoteLineItems(Id quoteId) {
        List<QuoteLineItem__c> items = [
            SELECT Id, Line_Item_Type__c, Inventory__c, Inventory__r.Inventory_Name__c, 
                   Inventory__r.Billing_Unit__c, Inventory__r.Cost__c, 
                   Resource_Role__c, Resource_Role__r.Resource_Name__c, 
                   Resource_Role__r.Billing_Unit__c, Resource_Role__r.Cost__c,
                   Quantity__c, Unit_Price__c, Unit_Cost__c, Total__c, Billing__c,
                   Start_Date__c, End_Date__c, Discount__c, Base_Rate_Price__c, Base_Rate_Cost__c, Phase__c,
                   Duration__c
            FROM QuoteLineItem__c 
            WHERE Quote__c = :quoteId
        ];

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
        delete [SELECT Id FROM Quote__c WHERE Id = :quoteId];
    }

    @AuraEnabled
    public static Quote__c getQuoteDetails(Id quoteId) {
        return [
            SELECT Id, Name, Quote_Name__c, Account__c, Account__r.Name, 
                   Status__c, Start_Date__c, End_Date__c, Time_Period__c, 
                   Discount__c, SubTotal__c, Total__c, Margin__c, CreatedById
            FROM Quote__c 
            WHERE Id = :quoteId 
            LIMIT 1
        ];
    }

    @AuraEnabled
    public static void generateQuotePDF(Id quoteId, String notes) {
        // 1. Fetch Quote Details for Metadata & Naming
        Quote__c q = [
            SELECT Name, Quote_Name__c, Total__c, Margin__c, SubTotal__c 
            FROM Quote__c 
            WHERE Id = :quoteId 
            LIMIT 1
        ];

        // 2. Determine Version Number
        Integer versionNumber = [
            SELECT count() 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :quoteId
        ] + 1;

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
        insert cv;
        
        // 6. Link to Quote
        Id conDocId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;
        
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = conDocId;
        cdl.LinkedEntityId = quoteId;
        cdl.ShareType = 'V';
        cdl.Visibility = 'AllUsers';
        insert cdl;
    }

    @AuraEnabled
    public static void deleteQuoteDocument(Id documentId) {
        delete [SELECT Id FROM ContentDocument WHERE Id = :documentId];
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getGeneratedPDFs(Id quoteId) {
        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId, 
                   ContentDocument.Title, 
                   ContentDocument.CreatedDate,
                   ContentDocument.CreatedBy.Name,
                   ContentDocument.LatestPublishedVersion.Description,
                   ContentDocument.LatestPublishedVersionId
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :quoteId 
            ORDER BY ContentDocument.CreatedDate DESC
        ];
        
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
        Quote__c q = [SELECT Account__c FROM Quote__c WHERE Id = :quoteId LIMIT 1];
        if (q.Account__c == null) return new List<Contact>();
        
        return [
            SELECT Id, Name, Email, Title 
            FROM Contact 
            WHERE AccountId = :q.Account__c 
            ORDER BY Name ASC
        ];
    }


    @AuraEnabled
    public static void sendQuoteEmail(Id contentVersionId, List<Id> contactIds, String manualEmails, String subject, String body) {
        // 1. Fetch File Content
        ContentVersion cv = [
            SELECT Title, VersionData, PathOnClient, FileExtension 
            FROM ContentVersion 
            WHERE Id = :contentVersionId 
            LIMIT 1
        ];

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        
        // 2. Add Contact-based Recipient emails
        for (Id cid : contactIds) {
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setTargetObjectId(cid);
            mail.setTreatTargetObjectAsRecipient(true);
            mail.setSaveAsActivity(true); 
            
            setupEmailTemplate(mail, subject, body, cv);
            emails.add(mail);
        }

        // 3. Add Additional Manual Recipient emails
        if (String.isNotBlank(manualEmails)) {
            List<String> adhocRecipients = manualEmails.split('[,;\\s]+');
            List<String> validEmails = new List<String>();
            for (String email : adhocRecipients) {
                if (String.isNotBlank(email.trim())) validEmails.add(email.trim());
            }

            if (!validEmails.isEmpty()) {
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setToAddresses(validEmails);
                setupEmailTemplate(mail, subject, body, cv);
                emails.add(mail);
            }
        }

        if (emails.isEmpty()) {
            throw new AuraHandledException('No recipients selected.');
        }

        // 4. Send and Check Results
        List<Messaging.SendEmailResult> results = Messaging.sendEmail(emails);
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
}