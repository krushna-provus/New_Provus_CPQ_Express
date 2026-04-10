import { LightningElement, track, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import LightningConfirm from 'lightning/confirm';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getPicklistValues } from 'lightning/uiObjectInfoApi';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import QUOTE_OBJECT from '@salesforce/schema/Quote__c';
import STATUS_FIELD from '@salesforce/schema/Quote__c.Status__c';
import createQuote from '@salesforce/apex/QuoteController.createQuote';
import deleteQuote from '@salesforce/apex/QuoteController.deleteQuote';
import getAccountOptions from '@salesforce/apex/ListViewController.getAccountOptions';
import deleteRecord from '@salesforce/apex/ListViewController.deleteRecord';
import TYPE_FIELD from '@salesforce/schema/Account.Type';
import INDUSTRY_FIELD from '@salesforce/schema/Account.Industry';
import INVENTORY_OBJECT from '@salesforce/schema/Inventory__c';
import BILLING_UNIT_FIELD from '@salesforce/schema/Inventory__c.Billing_Unit__c';
import RESOURCE_ROLE_OBJECT from '@salesforce/schema/Resource_Role__c';
import RESOURCE_BILLING_UNIT_FIELD from '@salesforce/schema/Resource_Role__c.Billing_Unit__c';
import getUserPersona from '@salesforce/apex/UserManagerController.getUserPersona';

export default class ExpressAppShell extends LightningElement {
    
    @track currentView = 'dashboard';
    @track showCreationModal = false;
    @track showCloneModal = false;
    @track showAccountCreationModal = false;
    
    // Record Detail Modal State
    @track showRecordDetailModal = false;
    @track detailRecordId = '';
    @track detailObjectApiName = '';
    @track showProductCreationModal = false;
    @track showAddonCreationModal = false;
    @track showResourceCreationModal = false;
    @track cloneTargetQuote = { id: '', name: '' };
    @track selectedQuoteId = '';
    @track selectedQuoteData = null;
    isSidebarOpen = true;
    @track enablementSettings = {
        showResources: true,
        showProducts: true,
        showAddons: true,
        productAsService: false
    };
    @track persona = '';

    @wire(getUserPersona)
    wiredPersona({ data, error }) {
        if (data) {
            this.persona = data;
        } else if (error) {
            console.error('Error fetching persona:', error);
        }
    }

    get isUserPersona() {
        return this.persona === 'User';
    }

    connectedCallback() {
        this.loadEnablementSettings();
    }

    loadEnablementSettings() {
        const saved = localStorage.getItem('provus_cpq_enablement');
        if (saved) {
            try {
                this.enablementSettings = JSON.parse(saved);
            } catch (e) {
                console.error('Failed to parse enablement settings', e);
            }
        }
    }

    handleSettingUpdate(event) {
        if (event.detail && event.detail.enablementSettings) {
            this.enablementSettings = { ...event.detail.enablementSettings };
        }
    }

    @track quoteStatusOptions = [
        { label: 'All Status', value: 'All' }
    ];

    @track accountOptions = [
        { label: 'All Accounts', value: '' }
    ];

    @track accountTypeOptions = [{ label: 'All Types', value: 'All' }];
    @track accountIndustryOptions = [{ label: 'All Industries', value: 'All' }];
    @track billingUnitOptions = [];
    @track resourceBillingUnitOptions = [];

    @track inventoryStatusOptions = [
        { label: 'All Status', value: 'All' },
        { label: 'Active', value: 'true' },
        { label: 'Not Active', value: 'false' }
    ];

    @track inventoryUsageOptions = [
        { label: 'All Items', value: 'All' },
        { label: 'In Use', value: 'In Use' },
        { label: 'Not Used', value: 'Not Used' }
    ];

    @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT })
    quoteObjectInfo;

    @wire(getPicklistValues, { 
        recordTypeId: '$quoteObjectInfo.data.defaultRecordTypeId', 
        fieldApiName: STATUS_FIELD 
    })
    wiredStatusValues({ error, data }) {
        if (data) {
            this.quoteStatusOptions = [
                { label: 'All Status', value: 'All' },
                ...data.values.map(val => ({ label: val.label, value: val.value }))
            ];
        } else if (error) {
            console.error('Error fetching Status picklist values:', error);
        }
    }

    @wire(getPicklistValues, { 
        recordTypeId: '012000000000000AAA', // Standard Master RT
        fieldApiName: TYPE_FIELD 
    })
    wiredTypeValues({ error, data }) {
        if (data) {
            this.accountTypeOptions = [
                { label: 'All Types', value: 'All' },
                ...data.values.map(val => ({ label: val.label, value: val.value }))
            ];
        }
    }

    @wire(getPicklistValues, { 
        recordTypeId: '012000000000000AAA', 
        fieldApiName: INDUSTRY_FIELD 
    })
    wiredIndustryValues({ error, data }) {
        if (data) {
            this.accountIndustryOptions = [
                { label: 'All Industries', value: 'All' },
                ...data.values.map(val => ({ label: val.label, value: val.value }))
            ];
        }
    }

    @wire(getObjectInfo, { objectApiName: INVENTORY_OBJECT })
    inventoryObjectInfo;

    @wire(getPicklistValues, { 
        recordTypeId: '$inventoryObjectInfo.data.defaultRecordTypeId', 
        fieldApiName: BILLING_UNIT_FIELD 
    })
    wiredBillingValues({ error, data }) {
        if (data) {
            this.billingUnitOptions = data.values.map(val => ({ label: val.label, value: val.value }));
        }
    }

    @wire(getObjectInfo, { objectApiName: RESOURCE_ROLE_OBJECT })
    resourceObjectInfo;

    @wire(getPicklistValues, { 
        recordTypeId: '$resourceObjectInfo.data.defaultRecordTypeId', 
        fieldApiName: RESOURCE_BILLING_UNIT_FIELD 
    })
    wiredResourceBillingValues({ error, data }) {
        if (data) {
            this.resourceBillingUnitOptions = data.values.map(val => ({ label: val.label, value: val.value }));
        }
    }

    wiredResultAccounts;

    @wire(getAccountOptions)
    wiredAccounts(result) {
        this.wiredResultAccounts = result;
        const { error, data } = result;
        if (data) {
            this.accountOptions = [
                { label: 'All Accounts', value: '' },
                ...data.map(acc => ({ label: acc.Name, value: acc.Id }))
            ];
        } else if (error) {
            console.error('Error fetching Account options:', error);
        }
    }

    // Dynamic Filter Configs
    get quoteFilters() {
        return [
            { label: 'Status', fieldName: 'Status__c', options: this.quoteStatusOptions },
            { label: 'Account', fieldName: 'Account__c', options: this.accountOptions }
        ];
    }

    get accountFilters() {
        return [
            { label: 'Account Type', fieldName: 'Type', options: this.accountTypeOptions },
            { label: 'Industry', fieldName: 'Industry', options: this.accountIndustryOptions }
        ];
    }

    get inventoryFilters() {
        return [
            { label: 'Status', fieldName: 'Is_Active__c', options: this.inventoryStatusOptions },
            { label: 'Usage', fieldName: '__usage', options: this.inventoryUsageOptions }
        ];
    }

    get resourceFilters() {
        return [
            { label: 'Status', fieldName: 'Is_Active__c', options: this.inventoryStatusOptions },
            { label: 'Usage', fieldName: '__usage', options: this.inventoryUsageOptions }
        ];
    }

    // View Configurations
    quoteColumns = [
        { label: '#', fieldName: 'serialNumber', type: 'number', initialWidth: 50 },
        { label: 'ID', fieldName: 'Name', type: 'button', typeAttributes: { label: { fieldName: 'Name' }, name: 'view_details', variant: 'base' }, initialWidth: 100 },
        { label: 'Quote Name', fieldName: 'Quote_Name__c', type: 'text' },
        { label: 'Account', fieldName: 'accountName', type: 'text' },
        { label: 'Status', fieldName: 'Status__c', type: 'text', initialWidth: 100 },
        { label: 'Created By', fieldName: 'createdByName', type: 'text' },
        { label: 'Created Date', fieldName: 'CreatedDate', type: 'date', typeAttributes: { day: '2-digit', month: 'short', year: 'numeric' } },
        { label: 'Total Amount', fieldName: 'Total__c', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
        { label: 'Discount %', fieldName: 'Discount__c', type: 'percent', initialWidth: 100 },
        { label: 'Margin %', fieldName: 'Margin__c', type: 'percent', initialWidth: 100 },
        {
            type: 'button-icon',
            initialWidth: 50,
            typeAttributes: {
                iconName: 'utility:copy',
                name: 'clone_quote',
                variant: 'bare',
                alternativeText: 'Clone',
                title: 'Clone'
            }
        },
        {
            type: 'button-icon',
            initialWidth: 50,
            typeAttributes: {
                iconName: 'utility:delete',
                name: 'delete_quote',
                variant: 'bare',
                alternativeText: 'Delete',
                title: 'Delete'
            }
        }
    ];

    get accountColumns() {
        return [
            { label: '#', fieldName: 'serialNumber', type: 'number', initialWidth: 50 },
            { label: 'Name', fieldName: 'Name', type: 'button', typeAttributes: { label: { fieldName: 'Name' }, name: 'view_record', variant: 'base' }, cellAttributes: { class: 'slds-text-title_bold' } },
            { label: 'Account Number', fieldName: 'AccountNumber', type: 'text', initialWidth: 120, hideInQuickAdd: true },
            { 
                label: 'Type', 
                fieldName: 'Type', 
                type: 'picklist',
                initialWidth: 120,
                typeAttributes: { 
                    options: this.accountTypeOptions.filter(opt => opt.value !== 'All') 
                } 
            },
            { 
                label: 'Industry', 
                fieldName: 'Industry', 
                type: 'picklist',
                initialWidth: 130,
                typeAttributes: { 
                    options: this.accountIndustryOptions.filter(opt => opt.value !== 'All') 
                } 
            },
            { label: 'Website', fieldName: 'Website', type: 'url', initialWidth: 150 },
            { label: 'Phone', fieldName: 'Phone', type: 'phone', initialWidth: 130 },
            {
                type: 'button-icon',
                initialWidth: 50,
                typeAttributes: {
                    iconName: 'utility:delete',
                    name: 'delete_account',
                    variant: 'bare',
                    alternativeText: 'Delete',
                    title: 'Delete'
                }
            }
        ];
    }

    get resourceColumns() {
        return [
            { label: '#', fieldName: 'serialNumber', type: 'number', initialWidth: 80 },
            { label: 'ID', type: 'button', typeAttributes: { label: { fieldName: 'Name' }, name: 'view_record', variant: 'base' }, cellAttributes: { class: 'slds-text-title_bold' } },
            { label: 'Role Name', fieldName: 'Resource_Name__c', type: 'text' },
            { 
                label: 'Billing Unit', 
                fieldName: 'Billing_Unit__c', 
                type: 'picklist',
                typeAttributes: { options: this.resourceBillingUnitOptions }
            },
            { label: 'Price', fieldName: 'Price__c', type: 'currency', initialWidth: 100, typeAttributes: { currencyCode: 'INR' } },
            { label: 'Cost', fieldName: 'Cost__c', type: 'currency', initialWidth: 100, typeAttributes: { currencyCode: 'INR' } },
            { label: 'Description', fieldName: 'Description__c', type: 'text' },
            { label: 'Active', fieldName: 'Is_Active__c', type: 'boolean', initialWidth: 80 },
            {
                type: 'button-icon',
                initialWidth: 50,
                typeAttributes: {
                    iconName: 'utility:delete',
                    name: 'delete_resource',
                    variant: 'bare',
                    alternativeText: 'Delete',
                    title: 'Delete'
                }
            }
        ];
    }

    get inventoryColumns() {
        return [
            { label: '#', fieldName: 'serialNumber', type: 'number', initialWidth: 80 },
            { label: 'ID', type: 'button', typeAttributes: { label: { fieldName: 'Name' }, name: 'view_record', variant: 'base' }, cellAttributes: { class: 'slds-text-title_bold' } },
            { label: 'Product Name', fieldName: 'Inventory_Name__c', type: 'text' },
            { 
                label: 'Billing Unit', 
                fieldName: 'Billing_Unit__c', 
                type: 'picklist',
                typeAttributes: { options: this.billingUnitOptions }
            },
            { label: 'Price', fieldName: 'Price__c', type: 'currency', initialWidth: 100 },
            { label: 'Cost', fieldName: 'Cost__c', type: 'currency', initialWidth: 100 },
            { label: 'Active', fieldName: 'Is_Active__c', type: 'boolean', initialWidth: 80 },
            {
                type: 'button-icon',
                initialWidth: 50,
                typeAttributes: {
                    iconName: 'utility:delete',
                    name: 'delete_inventory',
                    variant: 'bare',
                    alternativeText: 'Delete',
                    title: 'Delete'
                }
            }
        ];
    }

    get addonColumns() {
        return this.inventoryColumns.map(col => {
            if (col.label === 'Product Name') {
                return { ...col, label: 'Add-Ons Name' };
            }
            return col;
        });
    }

    productBaseFilter = JSON.stringify({ Type__c: 'Product' });
    addonBaseFilter = JSON.stringify({ Type__c: 'Add-Ons' });

    // Navigation Getter Methods
    get isDashboard() { return this.currentView === 'dashboard'; }
    get isQuotes() { return this.currentView === 'quotes'; }
    get isAccounts() { return this.currentView === 'accounts'; }
    get isResources() { return this.currentView === 'resources'; }
    get isProducts() { return this.currentView === 'products'; }
    get isAddOns() { return this.currentView === 'addons'; }
    get isAiAssistant() { return this.currentView === 'aiassistant'; }
    get isQuoteEditor() { return this.currentView === 'quote_editor'; }
    get isSettings() { return this.currentView === 'settings'; }

    get mainContentClass() {
        return 'main-content ' + (this.isSidebarOpen ? 'expanded' : 'full');
    }

    handleNavigation(event) {
        const { itemId, route } = event.detail;
        this.currentView = itemId;

        // Proactive refresh for Account Selection filters
        if (this.isQuotes || this.isDashboard) {
            try {
                if (this.wiredResultAccounts) {
                    refreshApex(this.wiredResultAccounts);
                }
            } catch (err) {
                console.warn('Navigation refresh failed:', err);
            }
        }

        // Refresh list view whenever switching to a data tab
        this.handleViewRefresh();
    }

    handleSidebarToggle(event) {
        this.isSidebarOpen = event.detail.isOpen;
    }

    handleViewRefresh() {
        // Small timeout to allow the DOM to update if we just switched views
        setTimeout(() => {
            try {
                const listView = this.template.querySelector('c-record-list-view');
                if (listView && typeof listView.handleRefresh === 'function') {
                    listView.handleRefresh();
                }
            } catch (err) {
                console.error('View refresh failed:', err);
            }
        }, 100);
    }

    handleOpenModal() {
        if (this.isQuotes || this.isDashboard) {
            this.showCreationModal = true;
        } else if (this.isAccounts) {
            this.showAccountCreationModal = true;
        } else if (this.isProducts) {
            this.showProductCreationModal = true;
        } else if (this.isAddOns) {
            this.showAddonCreationModal = true;
        } else if (this.isResources) {
            this.showResourceCreationModal = true;
        }
    }

    handleCloseResourceModal() {
        this.showResourceCreationModal = false;
    }

    handleResourceSave() {
        this.showResourceCreationModal = false;
        try {
            const listView = this.template.querySelector('c-record-list-view');
            if (this.isResources && listView) {
                listView.handleRefresh();
            }
        } catch (err) {
            console.error('Resource refresh error:', err);
        }
    }

    handleCloseAddonModal() {
        this.showAddonCreationModal = false;
    }

    handleAddonSave() {
        this.showAddonCreationModal = false;
        try {
            const listView = this.template.querySelector('c-record-list-view');
            if (this.isAddOns && listView) {
                listView.handleRefresh();
            }
        } catch (err) {
            console.error('Add-on refresh error:', err);
        }
    }

    handleCloseProductModal() {
        this.showProductCreationModal = false;
    }

    handleProductSave() {
        this.showProductCreationModal = false;
        try {
            const listView = this.template.querySelector('c-record-list-view');
            if (this.isProducts && listView) {
                listView.handleRefresh();
            }
        } catch (err) {
            console.error('Product refresh error:', err);
        }
    }

    handleCloseAccountModal() {
        this.showAccountCreationModal = false;
    }

    handleAccountSave() {
        this.showAccountCreationModal = false;
        // Refresh account options and the list view
        try {
            const listView = this.template.querySelector('c-record-list-view');
            if (this.isAccounts && listView) {
                listView.handleRefresh();
            }
            // Force refresh the account options wire for the Quote tab filter
            refreshApex(this.wiredResultAccounts);
        } catch (err) {
            console.error('Refresh error:', err);
        }
    }

    handleCloseModal() {
        this.showCreationModal = false;
    }

    handleQuoteSave(event) {
        this.showCreationModal = false;
        const quoteJson = JSON.stringify(event.detail);

        createQuote({ quoteJson })
            .then(quoteId => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Quote created successfully',
                        variant: 'success'
                    })
                );
                // Navigate to the editor for the new quote
                this.selectedQuoteId = quoteId;
                this.selectedQuoteData = { ...event.detail, Id: quoteId };
                this.currentView = 'quote_editor';
                console.log('New Quote Saved With ID:', quoteId);
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error creating quote',
                        message: error.body ? error.body.message : 'Unknown error',
                        variant: 'error'
                    })
                );
                console.error('Error:', error);
            });
    }

    async handleRowAction(event) {
        const { action, row } = event.detail;
        
        if (action.name === 'view_details') {
            this.selectedQuoteId = row.Id;
            this.selectedQuoteData = row;
            this.currentView = 'quote_editor';
        } else if (action.name === 'view_record') {
            this.detailRecordId = row.Id;
            if (this.currentView === 'accounts') this.detailObjectApiName = 'Account';
            else if (this.currentView === 'resources') this.detailObjectApiName = 'Resource_Role__c';
            else if (this.currentView === 'products' || this.currentView === 'addons') this.detailObjectApiName = 'Inventory__c';
            this.showRecordDetailModal = true;
        } else if (action.name === 'delete_quote') {
            const result = await LightningConfirm.open({
                message: 'Are you sure you want to delete this quote?',
                variant: 'headerless',
                label: 'Confirm Delete',
                theme: 'error'
            });

            if (result) {
                this.deleteQuoteRecord(row.Id);
            }
        } else if (action.name === 'clone_quote') {
            this.cloneTargetQuote = { id: row.Id, name: row.Quote_Name__c || row.Name };
            this.showCloneModal = true;
        } else if (action.name === 'delete_account') {
            const result = await LightningConfirm.open({
                message: `Are you sure you want to delete account "${row.Name}"?`,
                variant: 'headerless',
                label: 'Confirm Delete',
                theme: 'error'
            });

            if (result) {
                this.deleteAccountRecord(row.Id);
            }
        } else if (action.name === 'delete_inventory') {
            const result = await LightningConfirm.open({
                message: `Are you sure you want to delete product "${row.Inventory_Name__c || row.Name}"?`,
                variant: 'headerless',
                label: 'Confirm Delete',
                theme: 'error'
            });

            if (result) {
                this.deleteInventoryRecord(row.Id);
            }
        } else if (action.name === 'delete_resource') {
            const result = await LightningConfirm.open({
                message: `Are you sure you want to delete resource role "${row.Resource_Name__c || row.Name}"?`,
                variant: 'headerless',
                label: 'Confirm Delete',
                theme: 'error'
            });

            if (result) {
                this.deleteResourceRecord(row.Id);
            }
        }
    }

    handleCloseDetailModal() {
        this.showRecordDetailModal = false;
        this.detailRecordId = '';
        this.detailObjectApiName = '';
    }

    handleOpenAccountDetail(event) {
        this.detailRecordId = event.detail.accountId;
        this.detailObjectApiName = 'Account';
        this.showRecordDetailModal = true;
    }

    handleDetailSubmit() {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Record updated successfully',
                variant: 'success'
            })
        );
        this.handleCloseDetailModal();
        // Refresh the list view to show updated data
        const event = new CustomEvent('refresh');
        this.dispatchEvent(event); 
        // Need to force refresh somehow? We can toggle the view or the user can hit refresh button
    }

    deleteInventoryRecord(inventoryId) {
        deleteRecord({ recordId: inventoryId, objectName: 'Inventory__c' })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Inventory item deleted successfully',
                        variant: 'success'
                    })
                );
                
                // Refresh the list view
                const listView = this.template.querySelector('c-record-list-view');
                if (listView && typeof listView.handleRefresh === 'function') {
                    listView.handleRefresh();
                }
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error deleting inventory item',
                        message: (error && error.body) ? error.body.message : 'Unknown error',
                        variant: 'error'
                    })
                );
                console.error('Inventory Delete Error:', error);
            });
    }

    deleteAccountRecord(accountId) {
        deleteRecord({ recordId: accountId, objectName: 'Account' })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Account deleted successfully',
                        variant: 'success'
                    })
                );
                
                // Refresh the list view
                const listView = this.template.querySelector('c-record-list-view');
                if (listView && typeof listView.handleRefresh === 'function') {
                    listView.handleRefresh();
                }
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error deleting account',
                        message: (error && error.body) ? error.body.message : 'Unknown error. Check if account has related records.',
                        variant: 'error'
                    })
                );
                console.error('Account Delete Error:', error);
            });
    }

    deleteResourceRecord(resourceId) {
        deleteRecord({ recordId: resourceId, objectName: 'Resource_Role__c' })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Resource Role deleted successfully',
                        variant: 'success'
                    })
                );
                
                // Refresh the list view
                const listView = this.template.querySelector('c-record-list-view');
                if (listView && typeof listView.handleRefresh === 'function') {
                    listView.handleRefresh();
                }
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error deleting resource role',
                        message: (error && error.body) ? error.body.message : 'Unknown error',
                        variant: 'error'
                    })
                );
                console.error('Resource Delete Error:', error);
            });
    }

    handleCloneComplete() {
        this.showCloneModal = false;
        // Trigger refresh in the record list view
        const listView = this.template.querySelector('c-record-list-view');
        if (listView) {
            listView.handleRefresh();
        }
    }

    handleCloseCloneModal() {
        this.showCloneModal = false;
    }

    deleteQuoteRecord(quoteId) {
        deleteQuote({ quoteId })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Quote deleted successfully',
                        variant: 'success'
                    })
                );
                
                // 🔹 Robust Refresh Logic
                try {
                    const listView = this.template.querySelector('c-record-list-view');
                    if (listView && typeof listView.handleRefresh === 'function') {
                        listView.handleRefresh();
                    }
                } catch (refreshErr) {
                    console.error('Refresh Error:', refreshErr);
                }
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error deleting quote',
                        message: (error && error.body) ? error.body.message : 'Unknown error',
                        variant: 'error'
                    })
                );
                console.error('Delete Error:', error);
            });
    }

    handleViewQuote(event) {
        this.selectedQuoteId = event.detail.quoteId;
        this.selectedQuoteData = null; // Clear old data to trigger fresh load
        this.currentView = 'quote_editor';
    }

    handleCloseEditor() {
        this.currentView = 'quotes';
    }

    handleCloseSettings() {
        this.currentView = 'dashboard';
    }
}
