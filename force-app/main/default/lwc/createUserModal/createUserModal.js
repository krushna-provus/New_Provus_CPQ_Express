import { LightningElement, track } from 'lwc';
import createTeamMember from '@salesforce/apex/UserManagerController.createTeamMember';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class CreateUserModal extends LightningElement {
    @track isLoading = false;
    @track userData = {
        firstName: '',
        lastName: '',
        email: '',
        username: '',
        persona: 'User'
    };

    roles = [
        { 
            label: 'Admin', 
            value: 'Admin', 
            description: 'Full settings access and all Manager/User capabilities.',
            checked: false
        },
        { 
            label: 'Manager', 
            value: 'Manager', 
            description: 'Can approve/reject quotes and manage team data while inheriting User access.',
            checked: false
        },
        { 
            label: 'User', 
            value: 'User', 
            description: 'Can edit own quotes, view others read-only, and manage catalog/account data.',
            checked: true
        }
    ];

    handleInputChange(event) {
        const field = event.target.dataset.field;
        this.userData[field] = event.target.value;
        
        // Auto-fill username if empty or matching email
        if (field === 'email' && (!this.userData.username || this.userData.username === this.userData.email)) {
            this.userData.username = event.target.value;
            const usernameInput = this.template.querySelector('lightning-input[data-field="username"]');
            if (usernameInput) usernameInput.value = event.target.value;
        }
    }

    handleRoleChange(event) {
        const selectedValue = event.target.value;
        this.userData.persona = selectedValue;
        
        this.roles = this.roles.map(role => ({
            ...role,
            checked: role.value === selectedValue
        }));
    }

    handleClose() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleSave() {
        const allValid = [...this.template.querySelectorAll('lightning-input')]
            .reduce((validSoFar, inputCmp) => {
                inputCmp.reportValidity();
                return validSoFar && inputCmp.checkValidity();
            }, true);

        if (!allValid) return;

        this.isLoading = true;
        createTeamMember({ userDataJson: JSON.stringify(this.userData) })
            .then(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Team member created successfully',
                    variant: 'success'
                }));
                this.dispatchEvent(new CustomEvent('save'));
            })
            .catch(error => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error creating user',
                    message: error.body?.message || 'Unknown error',
                    variant: 'error'
                }));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }
}
