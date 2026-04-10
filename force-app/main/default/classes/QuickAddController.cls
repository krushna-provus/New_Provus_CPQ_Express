public with sharing class QuickAddController {
    
    @AuraEnabled
    public static Id saveRecord(String objectName, String fieldDataJson) {
        try {
            Map<String, Object> fieldData = (Map<String, Object>) JSON.deserializeUntyped(fieldDataJson);
            
            SObjectType sObjType = Schema.getGlobalDescribe().get(objectName);
            SObject record = sObjType.newSObject();
            
            Map<String, SObjectField> fieldMap = sObjType.getDescribe().fields.getMap();

            for (String fieldName : fieldData.keySet()) {
                if (fieldMap.containsKey(fieldName)) {
                    DescribeFieldResult dr = fieldMap.get(fieldName).getDescribe();
                    if (!dr.isCreateable()) continue;

                    Object value = fieldData.get(fieldName);
                    if (value == null || String.valueOf(value) == '') continue;

                    // Support specialized types
                    DisplayType dt = dr.getType();
                    if (dt == DisplayType.DOUBLE || dt == DisplayType.CURRENCY || dt == DisplayType.PERCENT) {
                        record.put(fieldName, Decimal.valueOf(String.valueOf(value)));
                    } else if (dt == DisplayType.INTEGER) {
                        record.put(fieldName, Integer.valueOf(String.valueOf(value)));
                    } else if (dt == DisplayType.BOOLEAN) {
                        record.put(fieldName, Boolean.valueOf(String.valueOf(value)));
                    } else if (dt == DisplayType.DATE) {
                        record.put(fieldName, Date.valueOf(String.valueOf(value)));
                    } else {
                        record.put(fieldName, String.valueOf(value));
                    }
                }
            }

            insert record;
            return record.Id;

        } catch (Exception e) {
            throw new AuraHandledException('Save Error: ' + e.getMessage());
        }
    }
}
