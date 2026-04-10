import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class AddonCreationModal extends LightningElement {

    handleCancel() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleSubmit() {
        const submitBtn = this.template.querySelector('[data-id="submit-btn"]');
        if (submitBtn) {
            submitBtn.click();
        }
    }

    handleSuccess(event) {
        const addonId = event.detail.id;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Add-On created successfully',
                variant: 'success'
            })
        );
        this.dispatchEvent(new CustomEvent('create', { detail: { id: addonId } }));
    }

    handleError(event) {
        console.error('Error creating add-on:', event.detail);
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error creating add-on',
                message: (event.detail && event.detail.message) ? event.detail.message : 'Unknown error',
                variant: 'error'
            })
        );
    }
}
