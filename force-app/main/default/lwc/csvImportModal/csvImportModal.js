import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import importCSVData from '@salesforce/apex/ImportController.importCSVData';

export default class CsvImportModal extends LightningElement {
    
    @api objectName;
    @api objectLabel;
    @api defaultValuesJson = '{}';

    @track fileName = '';
    @track fileData = null;
    @track isLoading = false;

    get isImportDisabled() {
        return !this.fileData || this.isLoading;
    }

    handleClose() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleFileChange(event) {
        const file = event.target.files[0];
        if (file) {
            this.fileName = file.name;
            const reader = new FileReader();
            reader.onload = () => {
                const base64 = reader.result.split(',')[1];
                this.fileData = base64;
            };
            reader.readAsDataURL(file);
        }
    }

    handleRemoveFile() {
        this.fileName = '';
        this.fileData = null;
    }

    handleImport() {
        if (!this.fileData) return;

        this.isLoading = true;
        importCSVData({
            base64Data: this.fileData,
            objectName: this.objectName,
            defaultValuesJson: this.defaultValuesJson
        })
        .then(result => {
            const { successCount, errorCount, errors } = result;
            
            if (successCount > 0) {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Import Successful',
                        message: `Successfully imported ${successCount} records into ${this.objectLabel}.`,
                        variant: 'success'
                    })
                );
            }

            if (errorCount > 0) {
                const firstError = errors.length > 0 ? errors[0] : 'Unknown validation error';
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Import Partial Failure',
                        message: `Encountered ${errorCount} errors. Example: ${firstError}`,
                        variant: 'error',
                        mode: 'sticky'
                    })
                );
            }

            this.dispatchEvent(new CustomEvent('importcomplete'));
        })
        .catch(error => {
            console.error('Import Error:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Import Failed',
                    message: (error.body && error.body.message) ? error.body.message : 'Unknown error',
                    variant: 'error'
                })
            );
        })
        .finally(() => {
            this.isLoading = false;
        });
    }
}
