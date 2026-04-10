public with sharing class ListViewController {
    
    @AuraEnabled(cacheable=true)
    public static PagedResult getRecords(String objectName, String fields, String searchKey, Integer pageSize, Integer pageNumber, String searchFieldsCsv, String filterJson) {
        Integer offset = (pageNumber - 1) * pageSize;
        
        String query = 'SELECT ' + fields + ' FROM ' + objectName;
        String countQuery = 'SELECT COUNT() FROM ' + objectName;
        String whereClause = '';
        
        // 1. Handle Search
        if (String.isNotBlank(searchKey) && String.isNotBlank(searchFieldsCsv)) {
            String escapedKey = '\'%' + String.escapeSingleQuotes(searchKey) + '%\'';
            List<String> searchFieldsList = searchFieldsCsv.split(',');
            List<String> searchConditions = new List<String>();
            
            for (String field : searchFieldsList) {
                searchConditions.add(field.trim() + ' LIKE ' + escapedKey);
            }
            whereClause += '(' + String.join(searchConditions, ' OR ') + ')';
        }
        
        // 2. Handle Dynamic Filters
        if (String.isNotBlank(filterJson)) {
            Map<String, Object> filters = (Map<String, Object>) JSON.deserializeUntyped(filterJson);
            for (String field : filters.keySet()) {
                Object val = filters.get(field);
                if (val != null && String.isNotBlank(String.valueOf(val)) && !String.valueOf(val).equalsIgnoreCase('All')) {
                    if (String.isNotBlank(whereClause)) whereClause += ' AND ';
                    String strVal = String.valueOf(val);

                    // 🛠️ Special Logic: Usage Tracking
                    if (field == '__usage') {
                        String lookupField = (objectName == 'Resource_Role__c') ? 'Resource_Role__c' : 'Inventory__c';
                        if (strVal.equalsIgnoreCase('In Use')) {
                            whereClause += 'Id IN (SELECT ' + lookupField + ' FROM QuoteLineItem__c)';
                        } else if (strVal.equalsIgnoreCase('Not Used')) {
                            whereClause += 'Id NOT IN (SELECT ' + lookupField + ' FROM QuoteLineItem__c)';
                        }
                    } 
                    // 🛠️ Special Logic: Numeric Range Filtering (Min)
                    else if (field.startsWith('__min_')) {
                        String actualField = field.substringAfter('__min_');
                        whereClause += String.escapeSingleQuotes(actualField) + ' >= ' + strVal;
                    }
                    // 🛠️ Special Logic: Numeric Range Filtering (Max)
                    else if (field.startsWith('__max_')) {
                        String actualField = field.substringAfter('__max_');
                        whereClause += String.escapeSingleQuotes(actualField) + ' <= ' + strVal;
                    }
                    // Handle Boolean fields
                    else if (strVal.equalsIgnoreCase('true') || strVal.equalsIgnoreCase('false')) {
                        whereClause += String.escapeSingleQuotes(field) + ' = ' + strVal;
                    } 
                    // Standard fields
                    else {
                        whereClause += String.escapeSingleQuotes(field) + ' = \'' + String.escapeSingleQuotes(strVal) + '\'';
                    }
                }
            }
        }
        
        if (String.isNotBlank(whereClause)) {
            query += ' WHERE ' + whereClause;
            countQuery += ' WHERE ' + whereClause;
        }
        
        query += ' ORDER BY CreatedDate DESC LIMIT ' + pageSize + ' OFFSET ' + offset;
        
        PagedResult result = new PagedResult();
        result.records = Database.query(query);
        result.totalCount = Database.countQuery(countQuery);
        return result;
    }

    @AuraEnabled
    public static void deleteRecord(Id recordId, String objectName) {
        String query = 'SELECT Id FROM ' + objectName + ' WHERE Id = :recordId LIMIT 1';
        SObject record = Database.query(query);
        delete record;
    }

    @AuraEnabled
    public static void deleteRecords(List<Id> recordIds, String objectName) {
        if (recordIds == null || recordIds.isEmpty()) return;
        String query = 'SELECT Id FROM ' + objectName + ' WHERE Id IN :recordIds';
        List<SObject> records = Database.query(query);
        delete records;
    }

    public class PagedResult {
        @AuraEnabled public List<SObject> records;
        @AuraEnabled public Integer totalCount;
    }

    @AuraEnabled(cacheable=true)
    public static List<Account> getAccountOptions() {
        return [SELECT Id, Name FROM Account ORDER BY Name LIMIT 100];
    }
}
