import { LightningElement, api, track, wire } from 'lwc';
import getRecords from '@salesforce/apex/ListViewController.getRecords';
import deleteRecords from '@salesforce/apex/ListViewController.deleteRecords';
import saveRecord from '@salesforce/apex/QuickAddController.saveRecord';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';

export default class RecordListView extends LightningElement {
    
    @api objectName;
    @api title;
    @api description;
    @api searchFields; // Fields to fetch, e.g., 'Id, Name, Status__c'
    @api searchPlaceholder = 'Search records...';
    @api hideSelection = false;
    @api searchFieldsCsv = 'Name';
    @api rangeField; // Numeric field for range filtering
    @api showPriceRange = false; // Toggle to show price/unit filters
    @api baseFilterJson = ''; 
    @api showImport = false; // Toggle to show Import CSV button
    @api filters = []; // Dynamic filter definitions from parent
    @api hideQuickAdd = false; // Toggle to hide the Quick Add feature
    @api hideNew = false; // Toggle to hide the New button
    @api autoQuickAdd = false; // Automatically open Quick Add on load

    @track records = [];
    @track filterStates = {}; 
    @track isImportModalOpen = false;
    @track searchKey = '';
    @track statusFilter = 'All';
    @track selectedAccountId = null;
    @track isLoading = false;
    @track isQuickAddMode = false;
    @track isQuickSaveLoading = false;
    
    // Import QuickAdd Controller
    @api saveRecordAction = 'QuickAddController.saveRecord';
    @track currentPage = 1;
    @track totalPages = 1;
    @track isFilterOpen = false;
    @track pageSize = 50;
    @track selectedRows = [];

    // 🛠️ View Settings State
    @track isViewSettingsOpen = false;
    @track currentDensity = 'comfy'; 
    @track columnSettings = []; 
    _originalColumns = [];

    @api 
    get columns() {
        return this.columnSettings
            .filter(col => col.isVisible)
            .map(col => this._originalColumns[col._index]);
    }

    set columns(value) {
        if (value) {
            this._originalColumns = [...value];
            this.initializeColumnSettings(value);
        }
    }

    connectedCallback() {
        this.loadDensityFromStorage();
        if (this.autoQuickAdd && !this.hideQuickAdd) {
            this.isQuickAddMode = true;
        }
    }

    loadDensityFromStorage() {
        const storageKey = `ProvusCPQ_Density_${this.objectName}`;
        const savedDensity = localStorage.getItem(storageKey);
        if (savedDensity) {
            this.currentDensity = savedDensity;
        }
    }

    initializeColumnSettings(cols) {
        const storageKey = `ProvusCPQ_ViewFields_${this.objectName}`;
        const savedFields = localStorage.getItem(storageKey);
        let visibilityMap = {};
        
        if (savedFields) {
            try {
                visibilityMap = JSON.parse(savedFields);
            } catch (err) {
                console.error('Error parsing saved fields:', err);
            }
        }

        this.columnSettings = cols.map((col, index) => {
            const isFixed = col.fieldName === 'serialNumber' || col.type === 'button-icon' || !col.label;
            const savedVisibility = visibilityMap[col.label];
            
            return {
                label: col.label || (col.type === 'button-icon' ? 'Action' : '#'),
                fieldName: col.fieldName,
                type: col.type,
                typeAttributes: col.typeAttributes,
                isVisible: savedVisibility !== undefined ? savedVisibility : true,
                isFixed: isFixed,
                _index: index
            };
        });
    }

    get visibleColumnCount() {
        return this.columnSettings.filter(c => c.isVisible).length;
    }

    get densityDefaultClass() {
        return `density-btn ${this.currentDensity === 'comfy' ? 'active' : ''}`;
    }

    get densityCompactClass() {
        return `density-btn ${this.currentDensity === 'compact' ? 'active' : ''}`;
    }

    get quickAddBtnVariant() {
        return this.isQuickAddMode ? 'brand' : 'neutral';
    }

    get filterButtonClass() {
        return `filter-btn action-btn ${this.isFilterOpen ? 'active' : ''}`;
    }

    get selectedCount() {
        return this.selectedRows.length;
    }

    get showSelectionBar() {
        return this.selectedRows.length > 0;
    }

    wiredResult;

    get filterJson() {
        const uiFilters = { ...this.filterStates };
        
        // Merge base filters from the parent if they exist
        if (this.baseFilterJson) {
            try {
                const baseFilters = JSON.parse(this.baseFilterJson);
                Object.assign(uiFilters, baseFilters);
            } catch (err) {
                console.error('Error parsing base filters:', err);
            }
        }
        
        return JSON.stringify(uiFilters);
    }

    @wire(getRecords, { 
        objectName: '$objectName', 
        fields: '$searchFields', 
        searchKey: '$searchKey', 
        pageSize: '$pageSize',
        pageNumber: '$currentPage',
        searchFieldsCsv: '$searchFieldsCsv',
        filterJson: '$filterJson'
    })
    wiredObjects(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            console.log('Record Data Received:', data);
            const { records, totalCount } = data;
            
            // 🔹 Map data with Absolute Null Safety
            this.records = records.map((record, index) => {
                return { 
                    ...record, 
                    serialNumber: ((this.currentPage - 1) * this.pageSize) + index + 1,
                    // Extremely safe relationship mapping
                    accountName: record.Account__r ? record.Account__r.Name : 'N/A',
                    createdByName: record.CreatedBy ? record.CreatedBy.Name : 'N/A',
                    // Force AccountNumber visibility (sometimes missing from Proxy keys if null)
                    AccountNumber: record.AccountNumber || '',
                    // Percentage Fields (datatable expects 0.1 for 10%)
                    Discount__c: record.Discount__c ? (record.Discount__c / 100) : 0,
                    Margin__c: record.Margin__c ? (record.Margin__c / 100) : 0
                };
            });
            this.totalPages = Math.ceil(totalCount / this.pageSize) || 1;
        } else if (error) {
            console.error('Record Fetch Error:', error);
            this.records = [];
        }
        this.isLoading = false;
    }

    get hasRecords() {
        return this.records && this.records.length > 0;
    }

    get isFirstPage() {
        return this.currentPage === 1;
    }

    get isLastPage() {
        return this.currentPage === this.totalPages;
    }

    get recordRange() {
        const start = ((this.currentPage - 1) * this.pageSize) + 1;
        const end = Math.min(this.currentPage * this.pageSize, (this.wiredResult.data ? this.wiredResult.data.totalCount : 0));
        const total = this.wiredResult.data ? this.wiredResult.data.totalCount : 0;
        return `Showing ${start}-${end} of ${total}`;
    }

    handleSearch(event) {
        this.searchKey = event.target.value;
    }

    toggleQuickAdd() {
        this.isQuickAddMode = !this.isQuickAddMode;
        if (this.isQuickAddMode) {
            this.isFilterOpen = false;
            this.isViewSettingsOpen = false;
        }
    }

    async handleQuickSave(event) {
        const fieldData = event.detail;
        this.isQuickSaveLoading = true;

        try {
            // Add base filters if any (e.g., Type__c = 'Product')
            const baseFilters = this.baseFilterJson ? JSON.parse(this.baseFilterJson) : {};
            const finalData = { ...fieldData, ...baseFilters };

            await saveRecord({ 
                objectName: this.objectName, 
                fieldDataJson: JSON.stringify(finalData) 
            });

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Quick Add Success',
                    message: `New ${this.title} record created successfully.`,
                    variant: 'success'
                })
            );

            // 1. Reset the quick add row state
            const quickAddRow = this.template.querySelector('c-quick-add-row');
            if (quickAddRow) {
                quickAddRow.resetRow();
                quickAddRow.focusFirst();
            }

            // 2. Refresh the table data
            await this.handleRefresh();

        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Quick Add Error',
                    message: error.body ? error.body.message : 'Unknown error',
                    variant: 'error'
                })
            );
        } finally {
            this.isQuickSaveLoading = false;
        }
    }

    handleFilterChange(event) {
        const fieldName = event.target.dataset.id;
        const value = event.target.value;
        this.filterStates = { ...this.filterStates, [fieldName]: value };
        this.currentPage = 1; // Reset to page 1 on filter change
    }

    toggleFilters() {
        this.isFilterOpen = !this.isFilterOpen;
    }

    handleMinChange(event) {
        if (!this.rangeField) return;
        const val = event.target.value;
        const key = `__min_${this.rangeField}`;
        this.filterStates = { ...this.filterStates, [key]: val };
        this.currentPage = 1;
    }

    handleMaxChange(event) {
        if (!this.rangeField) return;
        const val = event.target.value;
        const key = `__max_${this.rangeField}`;
        this.filterStates = { ...this.filterStates, [key]: val };
        this.currentPage = 1;
    }

    handleResetFilters() {
        this.filterStates = {};
        this.currentPage = 1;
        
        // Reset UI inputs directly
        const combos = this.template.querySelectorAll('.popover-combo');
        combos.forEach(cb => { cb.value = 'All'; });
        
        const inputs = this.template.querySelectorAll('.popover-input');
        inputs.forEach(input => { input.value = ''; });
    }

    // 🛠️ View Settings Handlers
    toggleViewSettings() {
        this.isViewSettingsOpen = !this.isViewSettingsOpen;
    }

    setDensityDefault() {
        this.currentDensity = 'comfy';
    }

    setDensityCompact() {
        this.currentDensity = 'compact';
    }

    handleFieldToggle(event) {
        const fieldName = event.target.dataset.id;
        this.columnSettings = this.columnSettings.map(col => {
            if (col.label === fieldName && !col.isFixed) {
                return { ...col, isVisible: event.target.checked };
            }
            return col;
        });
    }

    resetSettings() {
        this.currentDensity = 'comfy';
        this.initializeColumnSettings(this._originalColumns);
    }

    selectAllFields() {
        this.columnSettings = this.columnSettings.map(col => ({ ...col, isVisible: true }));
    }

    handleSaveSettings() {
        try {
            // 1. Save Fields Visibility
            const visibilityMap = {};
            this.columnSettings.forEach(col => {
                visibilityMap[col.label] = col.isVisible;
            });
            localStorage.setItem(`ProvusCPQ_ViewFields_${this.objectName}`, JSON.stringify(visibilityMap));

            // 2. Save Density
            localStorage.setItem(`ProvusCPQ_Density_${this.objectName}`, this.currentDensity);

            // 3. Close popover and show feedback
            this.isViewSettingsOpen = false;
            
            this.dispatchEvent(
                new CustomEvent('showtoast', {
                    detail: {
                        title: 'Settings Saved',
                        message: `View settings for ${this.title} persisted successfully.`,
                        variant: 'success'
                    },
                    bubbles: true,
                    composed: true
                })
            );
        } catch (err) {
            console.error('Error saving settings:', err);
        }
    }

    @api
    handleRefresh() {
        this.isLoading = true;
        refreshApex(this.wiredResult).finally(() => {
            this.isLoading = false;
        });
    }

    handleNew() {
        this.dispatchEvent(new CustomEvent('newrecord'));
    }

    handleImport() {
        this.isImportModalOpen = true;
    }

    handleCloseImport() {
        this.isImportModalOpen = false;
    }

    handleImportComplete() {
        this.isImportModalOpen = false;
        this.handleRefresh();
    }

    handleAiAssistant() {
        this.dispatchEvent(new CustomEvent('aiassistant'));
    }

    handleRowAction(event) {
        this.dispatchEvent(new CustomEvent('rowaction', {
            detail: event.detail
        }));
    }

    prevPage() {
        if (this.currentPage > 1) this.currentPage--;
    }

    nextPage() {
        if (this.currentPage < this.totalPages) this.currentPage++;
    }

    // 🔹 Bulk Selection Handlers
    handleRowSelection(event) {
        this.selectedRows = event.detail.selectedRows.map(row => row.Id);
    }

    handleClearSelection() {
        this.selectedRows = [];
        const dt = this.template.querySelector('lightning-datatable');
        if (dt) dt.selectedRows = [];
    }

    async handleBulkDelete() {
        const result = await LightningConfirm.open({
            message: `Are you sure you want to delete ${this.selectedCount} records? This action cannot be undone.`,
            variant: 'headerless',
            label: 'Confirm Bulk Delete',
            theme: 'error'
        });

        if (result) {
            this.isLoading = true;
            deleteRecords({ 
                recordIds: this.selectedRows, 
                objectName: this.objectName 
            })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: `${this.selectedCount} records deleted successfully`,
                        variant: 'success'
                    })
                );
                this.handleClearSelection();
                return refreshApex(this.wiredResult);
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error deleting records',
                        message: error.body ? error.body.message : 'Unknown error',
                        variant: 'error'
                    })
                );
            })
            .finally(() => {
                this.isLoading = false;
            });
        }
    }
}
