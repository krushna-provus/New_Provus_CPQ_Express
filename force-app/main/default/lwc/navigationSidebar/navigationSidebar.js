import { LightningElement, track, wire, api } from 'lwc';
import getUserPersona from '@salesforce/apex/UserManagerController.getUserPersona';
import PROVUS_SYMBOL from '@salesforce/resourceUrl/ProvusSymbol';

export default class NavigationSidebar extends LightningElement {

    isOpen = true;
    activeItem = 'dashboard';
    userPersona = '';
    provusSymbol = PROVUS_SYMBOL;

    @api enablementSettings = {
        showResources: true,
        showProducts: true,
        showAddons: true
    };

    // Base menu items
    _menuItemsRaw = [
        { id: 'dashboard', label: 'Dashboard',       icon: 'utility:apps',         route: 'dashboard' },
        { id: 'quotes',    label: 'Quotes',          icon: 'standard:quotes',      route: 'quotes' },
        { id: 'accounts',  label: 'Accounts',        icon: 'standard:account',     route: 'accounts' },
        { id: 'resources', label: 'Resource Roles',  icon: 'standard:people',      route: 'resources',  type: 'Resources' },
        { id: 'products',  label: 'Products',        icon: 'standard:product',     route: 'products',   type: 'Products' },
        { id: 'addons',    label: 'Add-ons',         icon: 'standard:service_contract', route: 'addons',  type: 'Addons' },
        { id: 'aiassistant',label: 'AI Assistant',    icon: 'utility:sparkle',      route: 'aiassistant' }
    ];

    get menuItems() {
        return this._menuItemsRaw
            .filter(item => {
                if (item.type === 'Resources') return this.enablementSettings.showResources;
                if (item.type === 'Products') return this.enablementSettings.showProducts;
                if (item.type === 'Addons') return this.enablementSettings.showAddons;
                if (item.adminOnly) return (this.userPersona === 'Admin' || this.userPersona === 'Manager');
                return true;
            })
            .map(item => ({
                ...item,
                computedClass: 'slds-nav-vertical__action' + (item.id === this.activeItem ? ' active' : '')
            }));
    }

    footerItemsRaw = [
        { id: 'settings',  label: 'Settings',        icon: 'utility:settings',        route: 'settings', computedClass: 'menu-btn' }
    ];

    @track footerItems = [];

    @wire(getUserPersona)
    wiredPersona({ data }) {
        if (data) {
            this.userPersona = data;
            this._updateComputedClasses();
        }
    }

    get sidebarClass() {
        return this.isOpen ? 'sidebar sidebar-open' : 'sidebar sidebar-closed';
    }

    // FIX: replace duplicate class + class:rotated with a single computed class getter
    get toggleButtonClass() {
        return this.isOpen ? 'toggle-button' : 'toggle-button rotated';
    }

    // FIX: swap icon direction based on open/closed state
    get toggleIcon() {
        return this.isOpen ? 'utility:chevronleft' : 'utility:chevronright';
    }

    get toggleTitle() {
        return this.isOpen ? 'Collapse sidebar' : 'Expand sidebar';
    }

    connectedCallback() {
        this._updateComputedClasses();
        this._dispatchToggle();
    }

    toggleSidebar() {
        this.isOpen = !this.isOpen;
        this._dispatchToggle();
    }

    _dispatchToggle() {
        this.dispatchEvent(new CustomEvent('sidebartoggle', {
            detail: { isOpen: this.isOpen }
        }));
    }

    handleMenuClick(e) {
        const itemId = e.currentTarget.dataset.itemId;
        this.activeItem = itemId;
        this._updateComputedClasses();         // FIX: recompute classes after selection

        this.dispatchEvent(new CustomEvent('itemselected', {
            detail: { itemId, route: this.getRouteById(itemId) }
        }));
    }

    // FIX: drive active styling from data, not template method calls
    _updateComputedClasses() {
        // menuItems is now a getter, no need to update it here
        this.footerItems = this.footerItemsRaw
            .filter(item => {
                if (item.id === 'settings') {
                    return (this.userPersona === 'Admin' || this.userPersona === 'Manager');
                }
                return true;
            })
            .map(item => ({
                ...item,
                computedClass: 'slds-nav-vertical__action' + (item.id === this.activeItem ? ' active' : '')
            }));
    }

    getRouteById(itemId) {
        const item = [...this.menuItems, ...this.footerItems].find(m => m.id === itemId);
        return item ? item.route : null;
    }
}