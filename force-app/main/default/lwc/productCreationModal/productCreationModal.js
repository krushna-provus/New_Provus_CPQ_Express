import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ProductCreationModal extends LightningElement {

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
        const productId = event.detail.id;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Product created successfully',
                variant: 'success'
            })
        );
        this.dispatchEvent(new CustomEvent('create', { detail: { id: productId } }));
    }

    handleError(event) {
        console.error('Error creating product:', event.detail);
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error creating product',
                message: (event.detail && event.detail.message) ? event.detail.message : 'Unknown error',
                variant: 'error'
            })
        );
    }
}
