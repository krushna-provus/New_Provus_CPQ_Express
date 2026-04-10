import { LightningElement, wire, track } from 'lwc';
import USER_ID from '@salesforce/user/Id';
import { getRecord } from 'lightning/uiRecordApi';
import NAME_FIELD from '@salesforce/schema/User.Name';
import getDashboardMetrics from '@salesforce/apex/DashboardController.getDashboardMetrics';
import getRecentQuotes from '@salesforce/apex/DashboardController.getRecentQuotes';

export default class Dashboard extends LightningElement {
    
    @wire(getDashboardMetrics) metrics;
    @wire(getRecentQuotes) recentQuotes;

    @wire(getRecord, { recordId: USER_ID, fields: [NAME_FIELD] })
    user;

    @track activeTab = 'All';

    get userName() {
        return this.user.data ? this.user.data.fields.Name.value : 'there';
    }

    // Status Tab Definitions
    tabs = [
        { label: 'All Items', value: 'All' },
        { label: 'Draft', value: 'Draft' },
        { label: 'In Review', value: 'In Review' },
        { label: 'Approved', value: 'Approved' },
        { label: 'Rejected', value: 'Rejected' },
        { label: 'Won', value: 'Closed Won' },
        { label: 'Lost', value: 'Closed Lost' }
    ];

    get currentDate() {
        const options = { weekday: 'long', year: 'numeric', month: 'long', day: 'numeric' };
        return new Date().toLocaleDateString('en-US', options);
    }

    get greeting() {
        const hour = new Date().getHours();
        if (hour < 12) return 'Good morning';
        if (hour < 17) return 'Good afternoon';
        return 'Good evening';
    }

    get kpiMetrics() {
        if (!this.metrics.data) return [];
        
        return [
            { 
                label: 'Awaiting Approval', 
                value: this.metrics.data.awaitingApprovalCount || 0, 
                subtext: 'Requires your attention',
                cardClass: 'kpi-card orange',
                trend: '+2',
                trendClass: 'metric-trend trend-down'
            },
            { 
                label: 'Low Margin Drafts', 
                value: this.metrics.data.lowMarginDraftsCount || 0, 
                subtext: 'At-risk opportunities',
                cardClass: 'kpi-card pink',
                trend: 'High Risk'
            },
            { 
                label: 'Draft Pipeline', 
                value: this.metrics.data.draftPipelineCount || 0, 
                subtext: this.metrics.data.draftAmount || '₹0.00',
                cardClass: 'kpi-card blue',
                trend: 'Active'
            },
            { 
                label: 'High Margin Deals', 
                value: this.metrics.data.highMarginDealsCount || 0, 
                subtext: '35%+ Profitability',
                cardClass: 'kpi-card teal',
                trend: 'Priority'
            },
            { 
                label: 'Won This Month', 
                value: this.metrics.data.wonThisMonthCount || 0, 
                subtext: this.metrics.data.wonAmount || '₹0.00',
                cardClass: 'kpi-card green',
                trend: '+12%',
                trendClass: 'metric-trend trend-up'
            }
        ];
    }

    get recentQuotesCount() {
        return this.recentQuotes.data ? this.recentQuotes.data.length : 0;
    }

    get filteredQuotes() {
        if (!this.recentQuotes.data) return [];
        if (this.activeTab === 'All') {
            return this.recentQuotes.data.map(q => ({
                ...q,
                badgeClass: this.getBadgeClass(q.Status__c)
            }));
        }
        
        return this.recentQuotes.data
            .filter(q => q.Status__c === this.activeTab)
            .map(q => ({
                ...q,
                badgeClass: this.getBadgeClass(q.Status__c)
            }));
    }

    // Dynamic Tab Rendering
    get statusTabs() {
        return this.tabs.map(tab => ({
            ...tab,
            className: `tab-item ${this.activeTab === tab.value ? 'active' : ''}`
        }));
    }

    getBadgeClass(status) {
        const base = 'badge-status ';
        if (status === 'Draft') return base + 'badge-draft';
        if (status === 'In Review') return base + 'badge-in-review';
        if (status === 'Approved') return base + 'badge-approved';
        if (status === 'Rejected') return base + 'badge-rejected';
        if (status === 'Closed Won') return base + 'badge-won';
        if (status === 'Closed Lost') return base + 'badge-lost';
        return base + 'badge-draft';
    }

    handleTabClick(event) {
        this.activeTab = event.currentTarget.dataset.tab;
    }

    handleOpenEditor(event) {
        const quoteId = event.currentTarget.dataset.id;
        this.dispatchEvent(new CustomEvent('viewquote', {
            detail: { quoteId }
        }));
    }

    handleCreateQuote() {
        this.dispatchEvent(new CustomEvent('createquote'));
    }
}