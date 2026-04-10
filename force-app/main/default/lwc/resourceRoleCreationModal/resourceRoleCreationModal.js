import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ResourceRoleCreationModal extends LightningElement {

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
        const roleId = event.detail.id;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Resource Role created successfully',
                variant: 'success'
            })
        );
        this.dispatchEvent(new CustomEvent('create', { detail: { id: roleId } }));
    }

    handleError(event) {
        console.error('Error creating resource role:', event.detail);
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error creating resource role',
                message: (event.detail && event.detail.message) ? event.detail.message : 'Unknown error',
                variant: 'error'
            })
        );
    }
}
