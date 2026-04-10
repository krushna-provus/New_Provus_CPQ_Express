public with sharing class ImportController {
    
    @AuraEnabled
    public static Map<String, Object> importCSVData(String base64Data, String objectName, String defaultValuesJson) {
        Map<String, Object> response = new Map<String, Object>();
        Integer successCount = 0;
        Integer errorCount = 0;
        List<String> errors = new List<String>();

        try {
            // 1. Decode Base64 CSV Data
            String csvString = EncodingUtil.base64Decode(base64Data).toString();
            List<String> lines = csvString.split('\n');
            if (lines.size() < 2) {
                throw new AuraHandledException('CSV file is empty or missing headers.');
            }

            // 2. Parse Headers (Case-Insensitive Map)
            String headerLine = lines[0].trim();
            List<String> headers = parseCSVRow(headerLine);
            
            // Get Object Describe for Case-Insensitive Field Mapping
            SObjectType sObjType = Schema.getGlobalDescribe().get(objectName);
            Map<String, SObjectField> fieldMap = sObjType.getDescribe().fields.getMap();
            Map<String, String> headerToApiName = new Map<String, String>();
            
            for (String header : headers) {
                String cleanHeader = header.trim();
                for (String apiName : fieldMap.keySet()) {
                    if (apiName.equalsIgnoreCase(cleanHeader)) {
                        headerToApiName.put(cleanHeader, apiName);
                        break;
                    }
                }
            }
            
            // 3. Parse Default Values safely
            if (String.isBlank(defaultValuesJson)) {
                defaultValuesJson = '{}';
            }
            Map<String, Object> defaultValues = (Map<String, Object>) JSON.deserializeUntyped(defaultValuesJson);

            // 4. Transform to Records
            List<SObject> recordsToInsert = new List<SObject>();
            for (Integer i = 1; i < lines.size(); i++) {
                String row = lines[i].trim();
                if (String.isEmpty(row)) continue;

                List<String> columns = parseCSVRow(row);
                SObject record = sObjType.newSObject();

                // Apply CSV values
                for (Integer j = 0; j < headers.size(); j++) {
                    String cleanHeader = headers[j].trim();
                    if (headerToApiName.containsKey(cleanHeader) && j < columns.size()) {
                        String apiName = headerToApiName.get(cleanHeader);
                        String value = columns[j].trim();
                        // Remove surrounding quotes if present
                        if (value.startsWith('"') && value.endsWith('"')) {
                            value = value.substring(1, value.length() - 1);
                        }
                        setFieldValue(record, apiName, value, fieldMap.get(apiName).getDescribe());
                    }
                }

                // Apply Default values (e.g., Type__c = 'Product')
                for (String fieldName : defaultValues.keySet()) {
                    if (fieldMap.containsKey(fieldName)) {
                        record.put(fieldName, defaultValues.get(fieldName));
                    }
                }

                recordsToInsert.add(record);
            }

            // 5. Perform Insert with detailed results
            if (!recordsToInsert.isEmpty()) {
                Database.SaveResult[] results = Database.insert(recordsToInsert, false);
                for (Integer i = 0; i < results.size(); i++) {
                    Database.SaveResult res = results[i];
                    if (res.isSuccess()) {
                        successCount++;
                    } else {
                        errorCount++;
                        String rowNum = String.valueOf(i + 2); // 1-indexed + header
                        errors.add('Row ' + rowNum + ': ' + res.getErrors()[0].getMessage());
                    }
                }
            }

            response.put('successCount', successCount);
            response.put('errorCount', errorCount);
            response.put('errors', errors);

        } catch (Exception e) {
            throw new AuraHandledException('Import Engine Error: ' + e.getMessage());
        }

        return response;
    }

    private static List<String> parseCSVRow(String row) {
        // Robust CSV splitter that respects quoted strings
        List<String> columns = new List<String>();
        Boolean inQuotes = false;
        String currentColumn = '';
        
        for (Integer i = 0; i < row.length(); i++) {
            String c = row.substring(i, i + 1);
            if (c == '"') {
                inQuotes = !inQuotes;
            } else if (c == ',' && !inQuotes) {
                columns.add(currentColumn);
                currentColumn = '';
            } else {
                currentColumn += c;
            }
        }
        columns.add(currentColumn); // Add the last column
        return columns;
    }

    private static void setFieldValue(SObject record, String fieldName, String value, DescribeFieldResult fieldDescribe) {
        if (String.isEmpty(value)) return;

        DisplayType fieldType = fieldDescribe.getType();

        try {
            if (fieldType == DisplayType.DOUBLE || fieldType == DisplayType.CURRENCY || fieldType == DisplayType.PERCENT) {
                record.put(fieldName, Decimal.valueOf(value));
            } else if (fieldType == DisplayType.INTEGER) {
                record.put(fieldName, Integer.valueOf(value));
            } else if (fieldType == DisplayType.BOOLEAN) {
                // Support True/False case-insensitively
                record.put(fieldName, Boolean.valueOf(value.toLowerCase()));
            } else if (fieldType == DisplayType.DATE) {
                record.put(fieldName, Date.valueOf(value));
            } else {
                record.put(fieldName, value);
            }
        } catch (Exception e) {
            System.debug('Error setting field ' + fieldName + ' with value ' + value + ': ' + e.getMessage());
        }
    }
}
