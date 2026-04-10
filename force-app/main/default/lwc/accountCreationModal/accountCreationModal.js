import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createAccount from '@salesforce/apex/AccountController.createAccount';

export default class AccountCreationModal extends LightningElement {
    isLoading = false;
    @track fields = {
        Name: '',
        AccountNumber: '',
        Type: '',
        Industry: '',
        Phone: '',
        Website: ''
    };

    handleInputChange(event) {
        this.fields[event.target.name] = event.target.value;
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleSubmit() {
        // Basic validation
        const allValid = [...this.template.querySelectorAll('lightning-input')]
            .reduce((validSoFar, inputCmp) => {
                inputCmp.reportValidity();
                return validSoFar && inputCmp.checkValidity();
            }, true);

        if (!allValid) return;

        this.isLoading = true;
        
        const accRecord = {
            sobjectType: 'Account',
            Name: this.fields.Name,
            AccountNumber: this.fields.AccountNumber,
            Type: this.fields.Type,
            Industry: this.fields.Industry,
            Phone: this.fields.Phone,
            Website: this.fields.Website
        };

        createAccount({ acc: accRecord })
            .then(result => {
                this.isLoading = false;
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Account created successfully',
                        variant: 'success'
                    })
                );
                this.dispatchEvent(new CustomEvent('create', { detail: { id: result } }));
            })
            .catch(error => {
                this.isLoading = false;
                let message = 'Unknown error';
                if (error.body && Array.isArray(error.body)) {
                    message = error.body.map(e => e.message).join(', ');
                } else if (typeof error.body?.message === 'string') {
                    message = error.body.message;
                } else if (typeof error.message === 'string') {
                    message = error.message;
                }
                
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error creating account',
                        message: message,
                        variant: 'error'
                    })
                );
            });
    }
}
