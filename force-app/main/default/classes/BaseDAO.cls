public with sharing class BaseDAO {
    
    public static Id doInsert(SObject record) {
        insert record;
        return record.Id;
    }

    public static void doInsert(List<SObject> records) {
        insert records;
    }

    public static void doUpdate(SObject record) {
        update record;
    }

    public static void doUpdate(List<SObject> records) {
        update records;
    }

    public static void doUpsert(SObject record) {
        upsert record;
    }

    public static void doUpsert(List<SObject> records) {
        upsert records;
    }

    public static void doDelete(SObject record) {
        delete record;
    }

    public static void doDelete(List<SObject> records) {
        delete records;
    }

    public static void doDelete(Id recordId) {
        if (recordId != null) {
            SObject record = recordId.getSObjectType().newSObject(recordId);
            delete record;
        }
    }
}
