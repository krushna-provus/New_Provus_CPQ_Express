import { LightningElement, api, track } from 'lwc';

export default class QuickAddRow extends LightningElement {
    
    @api columns = []; // Standard datatable columns
    @track rowData = {}; // Internal state for the current row
    @api isLoading = false;

    get inputColumns() {
        if (!this.columns) return [];

        // Filter and map columns to a usable input structure
        return this.columns
            .filter(col => col.fieldName && col.fieldName !== 'serialNumber' && col.type !== 'button-icon' && col.label !== 'ID' && !col.hideInQuickAdd)
            .map(col => {
                let inputType = 'text';
                let isPicklist = false;
                let isBoolean = false;
                let options = [];

                if (col.type === 'currency' || col.type === 'number') inputType = 'number';
                if (col.type === 'date') inputType = 'date';
                if (col.type === 'boolean') {
                    inputType = 'checkbox';
                    isBoolean = true;
                }
                if (col.type === 'picklist') {
                    isPicklist = true;
                    options = col.typeAttributes ? col.typeAttributes.options : [];
                }

                return {
                    label: col.label,
                    fieldName: col.fieldName,
                    inputType: inputType,
                    isPicklist: isPicklist,
                    isBoolean: isBoolean,
                    options: options,
                    value: this.rowData[col.fieldName] || (isBoolean ? false : ''),
                    required: col.fieldName === 'Name' || col.fieldName.includes('Name__c'), 
                    wrapperStyle: `width: ${col.initialWidth || '150'}px;`
                };
            });
    }

    connectedCallback() {
        // Initialize an empty data object
        this.resetRow();
    }

    renderedCallback() {
        if (!this._focusedOnce) {
            this.focusFirst();
            this._focusedOnce = true;
        }
    }

    handleInputChange(event) {
        const field = event.target.dataset.id;
        const val = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        this.rowData[field] = val;
    }

    handleKeyUp(event) {
        // 🔹 Focus Chain Logic (Enter Key)
        if (event.key === 'Enter') {
            const currentIndex = parseInt(event.target.dataset.index, 10);
            const allInputs = this.template.querySelectorAll('lightning-input');
            
            if (currentIndex < allInputs.length - 1) {
                // Focus next input
                allInputs[currentIndex + 1].focus();
            } else {
                // Final field - Save!
                this.handleSave();
            }
        } 
        // 🔹 Esc to Cancel
        else if (event.key === 'Escape') {
            this.handleCancel();
        }
    }

    @api
    focusFirst() {
        setTimeout(() => {
            const firstInput = this.template.querySelector('lightning-input');
            if (firstInput) firstInput.focus();
        }, 100);
    }

    handleSave() {
        if (this.isLoading) return; // Prevent multiple clicks
        
        // Dispatch save event with payload
        const saveEvent = new CustomEvent('save', {
            detail: { ...this.rowData }
        });
        this.dispatchEvent(saveEvent);
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }

    @api
    resetRow() {
        this.rowData = {};
        if (this.columns) {
            this.columns.forEach(col => {
                if (col.fieldName) {
                    // Default to True for Active checkboxes
                    this.rowData[col.fieldName] = (col.fieldName === 'Is_Active__c') ? true : '';
                }
            });
        }
    }
}
