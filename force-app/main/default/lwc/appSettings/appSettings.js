import { LightningElement, track, wire, api } from 'lwc';
import getTeamMembers from '@salesforce/apex/UserManagerController.getTeamMembers';
import getSeatStats from '@salesforce/apex/UserManagerController.getSeatStats';
import getUserPersona from '@salesforce/apex/UserManagerController.getUserPersona';
import { refreshApex } from '@salesforce/apex';

export default class AppSettings extends LightningElement {
    @track activeTab = 'General';
    @track isModalOpen = false;
    @track userPersona = 'User';

    wiredMembersResult;
    wiredStatsResult;
    @track teamMembers = [];
    @track stats = { totalSeats: 0, usedSeats: 0, availableSeats: 0 };

    navItemsBase = [
        { id: 'General', label: 'General', icon: 'utility:settings' },
        { id: 'Company Info', label: 'Company Info', icon: 'utility:company' },
        { id: 'PDF', label: 'PDF', icon: 'utility:page' },
        { id: 'Integrations', label: 'Integrations', icon: 'utility:link' },
        { id: 'Users', label: 'Users', icon: 'utility:groups', adminOnly: true }
    ];

    @wire(getUserPersona)
    wiredPersona({ data }) {
        if (data) {
            this.userPersona = data;
        }
    }

    get isForbidden() {
        return this.userPersona === 'User';
    }

    get navItems() {
        // Users can't see any settings tabs
        if (this.isForbidden) return [];

        return this.navItemsBase
            .filter(item => {
                // Only Admins see the Users tab
                if (item.adminOnly && this.userPersona !== 'Admin') return false;
                return true;
            })
            .map(item => ({
                ...item,
                className: `nav-item ${this.activeTab === item.id ? 'active' : ''}`
            }));
    }

    @wire(getTeamMembers)
    wiredMembers(result) {
        this.wiredMembersResult = result;
        if (result.data) {
            this.teamMembers = result.data.map(member => ({
                ...member,
                roleClass: `slds-badge ${this.getRoleBadgeClass(member.role)}`
            }));
        }
    }

    getRoleBadgeClass(role) {
        const r = role.toLowerCase();
        if (r.indexOf('admin') !== -1) return 'badge-admin';
        if (r.indexOf('manager') !== -1) return 'badge-manager';
        return 'badge-user';
    }

    @wire(getSeatStats)
    wiredStats(result) {
        this.wiredStatsResult = result;
        if (result.data) {
            this.stats = result.data;
        }
    }

    get isUsersTab() {
        return this.activeTab === 'Users' && this.userPersona === 'Admin';
    }

    get isGeneralTab() {
        return this.activeTab === 'General';
    }

    get activeTabLabel() {
        return this.isForbidden ? 'Forbidden' : this.activeTab;
    }

    @api enablementSettings = {
        showResources: true,
        showProducts: true,
        showAddons: true,
        productAsService: false
    };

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

    get resourceCardClass() {
        return `selection-card ${this.enablementSettings.showResources ? 'selected' : ''}`;
    }

    get productCardClass() {
        return `selection-card ${this.enablementSettings.showProducts ? 'selected' : ''}`;
    }

    get addonCardClass() {
        return `selection-card ${this.enablementSettings.showAddons ? 'selected' : ''}`;
    }

    handleCardClick(event) {
        const field = event.currentTarget.dataset.field;
        const newValue = !this.enablementSettings[field];
        
        this.enablementSettings = {
            ...this.enablementSettings,
            [field]: newValue
        };

        localStorage.setItem('provus_cpq_enablement', JSON.stringify(this.enablementSettings));
        
        this.dispatchEvent(new CustomEvent('settingupdate', {
            detail: { enablementSettings: this.enablementSettings },
            bubbles: true,
            composed: true
        }));
    }

    handleEnablementChange(event) {
        const field = event.target.dataset.field;
        const value = event.target.checked;
        
        this.enablementSettings = {
            ...this.enablementSettings,
            [field]: value
        };

        localStorage.setItem('provus_cpq_enablement', JSON.stringify(this.enablementSettings));
        
        // Dispatch event to shell
        this.dispatchEvent(new CustomEvent('settingupdate', {
            detail: { enablementSettings: this.enablementSettings },
            bubbles: true,
            composed: true
        }));
    }

    handleNavClick(event) {
        if (this.isForbidden) return;
        this.activeTab = event.currentTarget.dataset.id;
    }

    openCreateModal() {
        this.isModalOpen = true;
    }

    closeCreateModal() {
        this.isModalOpen = false;
    }

    handleUserSaved() {
        this.isModalOpen = false;
        refreshApex(this.wiredMembersResult);
        refreshApex(this.wiredStatsResult);
    }
}