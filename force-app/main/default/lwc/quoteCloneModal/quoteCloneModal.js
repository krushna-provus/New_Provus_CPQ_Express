import { LightningElement, api, track } from 'lwc';
import cloneQuote from '@salesforce/apex/QuoteController.cloneQuote';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class QuoteCloneModal extends LightningElement {
    @api quoteId;
    @api quoteName;
    @api accountOptions = [];

    @track selectedAccountId = '';
    @track isLoading = false;

    handleAccountChange(event) {
        this.selectedAccountId = event.detail.value;
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleClone() {
        this.isLoading = true;
        
        cloneQuote({ 
            quoteId: this.quoteId, 
            newAccountId: this.selectedAccountId 
        })
        .then(result => {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `Quote "${this.quoteName}" has been cloned successfully!`,
                variant: 'success'
            }));
            this.dispatchEvent(new CustomEvent('clonecomplete'));
        })
        .catch(error => {
            console.error('Clone Error:', error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error cloning quote',
                message: error.body ? error.body.message : 'Unknown error',
                variant: 'error'
            }));
        })
        .finally(() => {
            this.isLoading = false;
        });
    }
}
