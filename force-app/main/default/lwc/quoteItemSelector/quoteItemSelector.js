import LightningModal from 'lightning/modal';
import { track, wire, api } from 'lwc';
import getInventories from '@salesforce/apex/InventoryController.getInventories';
import getResourceRoles from '@salesforce/apex/ResourceRoleController.getResourceRoles';

export default class QuoteItemSelector extends LightningModal {
    @api enablementSettings = {
        showResources: true,
        showProducts: true,
        showAddons: true
    };

    @track currentCategory = 'Resource Role';
    @track searchTerm = '';
    @track catalogItems = [];
    @track selectedItems = [];

    connectedCallback() {
        // Set default category based on enablement
        if (!this.enablementSettings.showResources) {
            if (this.enablementSettings.showProducts) {
                this.currentCategory = 'Product';
            } else if (this.enablementSettings.showAddons) {
                this.currentCategory = 'Add-Ons';
            }
        }
    }

    @wire(getInventories)
    wiredInventory({ data }) {
        if (data) {
            data.forEach(inv => {
                this.catalogItems.push({
                    id: inv.Id,
                    name: inv.Inventory_Name__c,
                    type: inv.Type__c, // 'Product' or 'Add-Ons'
                    rate: inv.Price__c || 0,
                    cost: inv.Cost__c || 0,
                    billingUnit: inv.Billing_Unit__c || 'Each',
                    selected: false,
                    icon: inv.Type__c === 'Product' ? 'standard:product' : 'standard:service_contract'
                });
            });
            this.catalogItems = [...this.catalogItems];
        }
    }

    @wire(getResourceRoles)
    wiredResources({ data }) {
        if (data) {
            data.forEach(res => {
                this.catalogItems.push({
                    id: res.Id,
                    name: res.Resource_Name__c,
                    type: 'Resource Role',
                    rate: res.Price__c || 0,       // Base hourly rate
                    cost: res.Cost__c || 0,
                    billingUnit: res.Billing_Unit__c || 'Hour',
                    selected: false,
                    icon: 'standard:employee_organization'
                });
            });
            this.catalogItems = [...this.catalogItems];
        }
    }

    get resourceCount() { return this.catalogItems.filter(i => i.type === 'Resource Role').length; }
    get productCount() { return this.catalogItems.filter(i => i.type === 'Product').length; }
    get addonCount() { return this.catalogItems.filter(i => i.type === 'Add-Ons').length; }

    get filteredItems() {
        return this.catalogItems.filter(item => {
            const matchesCategory = item.type === this.currentCategory;
            const matchesSearch = item.name.toLowerCase().includes(this.searchTerm.toLowerCase());
            return matchesCategory && matchesSearch;
        });
    }

    get isResources() { return this.currentCategory === 'Resource Role'; }
    get isProducts() { return this.currentCategory === 'Product'; }
    get isAddons() { return this.currentCategory === 'Add-Ons'; }

    get resourceTabClass() { return `pill-tab ${this.isResources ? 'active' : ''}`.trim(); }
    get productTabClass() { return `pill-tab ${this.isProducts ? 'active' : ''}`.trim(); }
    get addonTabClass() { return `pill-tab ${this.isAddons ? 'active' : ''}`.trim(); }

    get noItemsSelected() { return this.selectedItems.length === 0; }

    handleTabSelect(event) {
        this.currentCategory = event.target.dataset.category;
    }

    handleSearch(event) {
        this.searchTerm = event.target.value;
    }

    handleItemSelect(event) {
        const itemId = event.target.dataset.id;
        const checked = event.target.checked;
        const item = this.catalogItems.find(i => i.id === itemId);
        if (item) {
            item.selected = checked;
            if (checked && !this.selectedItems.find(i => i.id === itemId)) {
                this.selectedItems.push({ ...item });
            } else if (!checked) {
                this.selectedItems = this.selectedItems.filter(i => i.id !== itemId);
            }
        }
    }

    handleCancel() {
        this.close(null);
    }

    handleAddItems() {
        this.close(this.selectedItems);
    }
}
