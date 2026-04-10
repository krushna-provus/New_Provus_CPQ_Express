public with sharing class UserManagerController {
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getSeatStats() {
        Integer totalSeats = 5;
        Integer usedSeats = UserDAO.getActiveCPQUserCount();
        
        return new Map<String, Object>{
            'totalSeats' => totalSeats,
            'usedSeats' => usedSeats,
            'availableSeats' => totalSeats - usedSeats
        };
    }

    @AuraEnabled(cacheable=true)
    public static String getUserPersona() {
        Id userId = UserInfo.getUserId();
        
        // 1. Check for specific Permission Set assignments first
        List<PermissionSetAssignment> assignments = UserDAO.getPermissionSetAssignments(userId, new List<String>{'CPQ_Manager', 'CPQ_User'});
        
        String assignedPermSet = '';
        if (!assignments.isEmpty()) {
            assignedPermSet = assignments[0].PermissionSet.Name;
        }

        if (assignedPermSet == 'CPQ_Manager') return 'Manager';
        if (assignedPermSet == 'CPQ_User') return 'User';

        // 2. Fallback to Profile check for Admin
        String profileName = UserDAO.getProfileNameById(UserInfo.getProfileId());
        
        if (profileName.contains('System Administrator') || 
            profileName.contains('CPQ Admin')) {
            return 'Admin';
        }

        if (profileName.contains('Manager')) return 'Manager';
        if (profileName.contains('User')) return 'User';
        
        return 'User';
    }

    @AuraEnabled(cacheable=true)
    public static List<UserWrapper> getTeamMembers() {
        List<UserWrapper> members = new List<UserWrapper>();
        List<User> users = UserDAO.getActiveTeamMembers();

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

            // 1. Resolve Profile
            String profileName = (persona == 'Admin') ? 'CPQ Admin' : (persona == 'Manager' ? 'CPQ Manager Profile' : 'CPQ User Profile');
            Profile p = UserDAO.getProfileByName(profileName);
            if (p == null) {
                throw new AuraHandledException('Profile not found: ' + profileName);
            }

            // 1.2 Resolve Role
            String roleDevName = (persona == 'Admin') ? 'System_Administrator' : (persona == 'Manager' ? 'Manager' : 'User');
            UserRole role = UserDAO.getUserRoleByDevName(roleDevName);
            Id roleId = (role != null) ? role.Id : null;

            // 1.5 Find existing Manager if persona is User
            Id managerId = null;
            if (persona == 'User') {
                User m = UserDAO.getLatestActiveManager('CPQ Manager Profile');
                if (m != null) managerId = m.Id;
            }
            
            // 2. Create User Record with Unique Username Suffix
            // Salesforce usernames must be globally unique across all orgs.
            String uniqueUsername = username;
            if (!uniqueUsername.contains('.cpqexp')) {
                uniqueUsername += '.cpqexp';
            }

            User newUser = new User(
                FirstName = firstName,
                LastName = lastName,
                Email = email,
                Username = uniqueUsername,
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

            BaseDAO.doInsert(newUser);

            // 3. Assign Permission Set
            if (persona == 'Manager' || persona == 'User') {
                String permSetName = (persona == 'Manager') ? 'CPQ_Manager' : 'CPQ_User';
                PermissionSet ps = UserDAO.getPermissionSetByName(permSetName);
                
                if (ps != null) {
                    BaseDAO.doInsert(new PermissionSetAssignment(
                        AssigneeId = newUser.Id,
                        PermissionSetId = ps.Id
                    ));
                }
            }
        } catch (Exception e) {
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
