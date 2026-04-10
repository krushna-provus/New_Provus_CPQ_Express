public with sharing class DocumentDAO {

    public static ContentVersion getVersionById(Id versionId) {
        return [
            SELECT Title, VersionData, PathOnClient, FileExtension 
            FROM ContentVersion 
            WHERE Id = :versionId 
            LIMIT 1
        ];
    }

    public static List<ContentDocumentLink> getLinksByLinkedEntityId(Id entityId) {
        return [
            SELECT ContentDocumentId, 
                   ContentDocument.Title, 
                   ContentDocument.CreatedDate,
                   ContentDocument.CreatedBy.Name,
                   ContentDocument.LatestPublishedVersion.Description,
                   ContentDocument.LatestPublishedVersionId
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :entityId 
            ORDER BY ContentDocument.CreatedDate DESC
        ];
    }

    public static Integer getLinkCountByEntityId(Id entityId) {
        return [
            SELECT count() 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :entityId
        ];
    }

    public static Id getContentDocumentIdByVersionId(Id versionId) {
        return [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :versionId LIMIT 1].ContentDocumentId;
    }
}
