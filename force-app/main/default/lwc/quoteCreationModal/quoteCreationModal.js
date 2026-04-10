import { LightningElement, track, wire } from 'lwc';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import QUOTE_OBJECT from '@salesforce/schema/Quote__c';
import TIME_PERIOD_FIELD from '@salesforce/schema/Quote__c.Time_Period__c';

export default class QuoteCreationModal extends LightningElement {
    
    @track quoteData = {
        Quote_Name__c: '',
        Account__c: null,
        Opportunity__c: null,
        Description__c: '',
        Start_Date__c: new Date().toISOString().split('T')[0], // Default to today
        End_Date__c: null,
        Time_Period__c: 'Months'
    };

    get today() {
        return new Date().toISOString().split('T')[0];
    }

    timePeriodOptions = [];

    // 🔹 Fetch Object Info to get default Record Type ID
    @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT })
    quoteObjectInfo;

    // 🔹 Fetch Picklist Values for Time Period
    @wire(getPicklistValues, { 
        recordTypeId: '$quoteObjectInfo.data.defaultRecordTypeId', 
        fieldApiName: TIME_PERIOD_FIELD 
    })
    wiredPicklistValues({ error, data }) {
        if (data) {
            this.timePeriodOptions = data.values;
        } else if (error) {
            console.error('Error fetching picklist values:', error);
            // Fallback to defaults
            this.timePeriodOptions = [
                { label: 'Months', value: 'Months' },
                { label: 'Weeks', value: 'Weeks' },
                { label: 'Days', value: 'Days' }
            ];
        }
    }

    handleFieldChange(event) {
        const fieldName = event.target.dataset.apiName;
        // Standard LWC input handler
        const value = event.detail ? (event.detail.recordId || event.target.value) : event.target.value;
        this.quoteData = { ...this.quoteData, [fieldName]: value };
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleCreate() {
        // Validation check
        if (!this.quoteData.Quote_Name__c || !this.quoteData.Account__c || !this.quoteData.Start_Date__c) {
            console.warn('Missing required fields.');
            return;
        }

        this.dispatchEvent(new CustomEvent('create', {
            detail: this.quoteData
        }));
    }
}
