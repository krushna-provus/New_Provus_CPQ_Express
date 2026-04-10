public with sharing class UserDAO {
    
    public static Integer getActiveCPQUserCount() {
        return [
            SELECT COUNT() 
            FROM User 
            WHERE IsActive = true 
            AND (Profile.Name LIKE 'CPQ%' OR Profile.Name = 'System Administrator')
        ];
    }

    public static List<PermissionSetAssignment> getPermissionSetAssignments(Id userId, List<String> permSetNames) {
        return [
            SELECT PermissionSet.Name 
            FROM PermissionSetAssignment 
            WHERE AssigneeId = :userId 
            AND PermissionSet.Name IN :permSetNames
        ];
    }

    public static String getProfileNameById(Id profileId) {
        List<Profile> profiles = [SELECT Name FROM Profile WHERE Id = :profileId LIMIT 1];
        return profiles.isEmpty() ? '' : profiles[0].Name;
    }

    public static Profile getProfileByName(String profileName) {
        List<Profile> profiles = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        return profiles.isEmpty() ? null : profiles[0];
    }

    public static UserRole getUserRoleByDevName(String devName) {
        List<UserRole> roles = [SELECT Id FROM UserRole WHERE DeveloperName = :devName LIMIT 1];
        return roles.isEmpty() ? null : roles[0];
    }

    public static List<User> getActiveTeamMembers() {
        return [
            SELECT Id, Name, Email, Profile.Name, IsActive, LastLoginDate 
            FROM User 
            WHERE IsActive = true 
            AND (Profile.Name LIKE 'CPQ%' OR Profile.Name = 'System Administrator')
            ORDER BY Name ASC
        ];
    }

    public static User getLatestActiveManager(String managerProfileName) {
        List<User> managers = [
            SELECT Id FROM User 
            WHERE Profile.Name = :managerProfileName 
            AND IsActive = true 
            ORDER BY LastLoginDate DESC NULLS LAST 
            LIMIT 1
        ];
        return managers.isEmpty() ? null : managers[0];
    }

    public static PermissionSet getPermissionSetByName(String name) {
        List<PermissionSet> permSets = [SELECT Id FROM PermissionSet WHERE Name = :name LIMIT 1];
        return permSets.isEmpty() ? null : permSets[0];
    }
}
