public with sharing class UserManagerController {
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getSeatStats() {
        // In a real scenario, this might come from a custom setting or license counts
        // For this demo/express app, we'll use some dummy logic with actual user counts
        Integer totalSeats = 5;
        Integer usedSeats = [SELECT COUNT() FROM User WHERE IsActive = true AND (Profile.Name LIKE 'CPQ%' OR Profile.Name = 'System Administrator')];
        
        return new Map<String, Object>{
            'totalSeats' => totalSeats,
            'usedSeats' => usedSeats,
            'availableSeats' => totalSeats - usedSeats
        };
    }

    @AuraEnabled(cacheable=true)
    public static String getUserPersona() {
        Id userId = UserInfo.getUserId();
        
        // 1. Check for specific Permission Set assignments first (most reliable)
        List<PermissionSetAssignment> assignments = [
            SELECT PermissionSet.Name 
            FROM PermissionSetAssignment 
            WHERE AssigneeId = :userId 
            AND PermissionSet.Name IN ('CPQ_Manager', 'CPQ_User')
        ];
        
        String assignedPermSet = '';
        if (!assignments.isEmpty()) {
            assignedPermSet = assignments[0].PermissionSet.Name;
        }

        if (assignedPermSet == 'CPQ_Manager') return 'Manager';
        if (assignedPermSet == 'CPQ_User') return 'User';

        // 2. Fallback to Profile check for Admin or if no CPQ PermSet is found
        String profileName = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId() LIMIT 1].Name;
        
        if (profileName.contains('System Administrator') || 
            profileName.contains('CPQ Admin') || 
            profileName.contains('CPQ Admin Profile')) {
            return 'Admin';
        }

        // If it's a new user without permset yet, default based on profile name substring
        if (profileName.contains('Manager')) return 'Manager';
        if (profileName.contains('User')) return 'User';
        
        return 'User'; // Default fallback
    }

    @AuraEnabled(cacheable=true)
    public static List<UserWrapper> getTeamMembers() {
        List<UserWrapper> members = new List<UserWrapper>();
        
        // Query users with their profiles and latest login
        List<User> users = [
            SELECT Id, Name, Email, Profile.Name, IsActive, LastLoginDate 
            FROM User 
            WHERE IsActive = true 
            AND (Profile.Name LIKE 'CPQ%' OR Profile.Name = 'System Administrator')
            ORDER BY Name ASC
        ];

        for (User u : users) {
            members.add(new UserWrapper(u));
        }

        return members;
    }

    @AuraEnabled
    public static void createTeamMember(String userDataJson) {
        try {
            Map<String, Object> userData = (Map<String, Object>) JSON.deserializeUntyped(userDataJson);
            
            String firstName = (String) userData.get('firstName');
            String lastName = (String) userData.get('lastName');
            String email = (String) userData.get('email');
            String username = (String) userData.get('username');
            String persona = (String) userData.get('persona');

            // 1. Resolve Profile ID
            String profileName = '';
            if (persona == 'Admin') profileName = 'CPQ Admin';
            else if (persona == 'Manager') profileName = 'CPQ Manager Profile';
            else profileName = 'CPQ User Profile';

            List<Profile> profiles = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
            if (profiles.isEmpty()) {
                throw new AuraHandledException('Profile not found: ' + profileName + '. Please ensure the profiles are created in the org.');
            }
            Profile p = profiles[0];

            // 1.2 Resolve Role ID
            String roleDevName = '';
            if (persona == 'Admin') roleDevName = 'System_Administrator';
            else if (persona == 'Manager') roleDevName = 'Manager';
            else roleDevName = 'User';

            List<UserRole> roles = [SELECT Id FROM UserRole WHERE DeveloperName = :roleDevName LIMIT 1];
            Id roleId = roles.isEmpty() ? null : roles[0].Id;

            // 1.5 Find existing Manager if persona is User
            Id managerId = null;
            if (persona == 'User') {
                List<User> managers = [
                    SELECT Id FROM User 
                    WHERE Profile.Name = 'CPQ Manager Profile' 
                    AND IsActive = true 
                    ORDER BY LastLoginDate DESC NULLS LAST 
                    LIMIT 1
                ];
                if (!managers.isEmpty()) {
                    managerId = managers[0].Id;
                }
            }
            
            // 2. Create User Record
            User newUser = new User(
                FirstName = firstName,
                LastName = lastName,
                Email = email,
                Username = username,
                Alias = (lastName.length() > 8 ? lastName.substring(0, 8) : lastName),
                ProfileId = p.Id,
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                TimeZoneSidKey = 'America/Los_Angeles',
                UserPreferencesLightningExperiencePreferred = true,
                ManagerId = managerId,
                UserRoleId = roleId
            );

            insert newUser;

            // 3. Assign Permission Set based on Profile/Persona
            if (persona == 'Manager' || persona == 'User') {
                String permSetName = (persona == 'Manager') ? 'CPQ_Manager' : 'CPQ_User';
                List<PermissionSet> permSets = [SELECT Id FROM PermissionSet WHERE Name = :permSetName LIMIT 1];
                
                if (!permSets.isEmpty()) {
                    PermissionSet ps = permSets[0];
                    insert new PermissionSetAssignment(
                        AssigneeId = newUser.Id,
                        PermissionSetId = ps.Id
                    );
                }
            }
        } catch (Exception e) {
            System.debug('Error in createTeamMember: ' + e.getMessage());
            throw new AuraHandledException('Error creating team member: ' + e.getMessage());
        }
    }

    public class UserWrapper {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        @AuraEnabled public String email;
        @AuraEnabled public String role;
        @AuraEnabled public Boolean isActive;
        @AuraEnabled public String lastActive;
        @AuraEnabled public String initials;

        public UserWrapper(User u) {
            this.id = u.Id;
            this.name = u.Name;
            this.email = u.Email;
            this.role = u.Profile.Name.replace(' Profile', '').replace('CPQ ', '');
            this.isActive = u.IsActive;
            this.lastActive = u.LastLoginDate != null ? u.LastLoginDate.format('MMM dd, yyyy') : 'Never';
            
            String[] names = u.Name.split(' ');
            this.initials = names.size() > 1 ? names[0].substring(0,1) + names[1].substring(0,1) : names[0].substring(0,1);
        }
    }
}
