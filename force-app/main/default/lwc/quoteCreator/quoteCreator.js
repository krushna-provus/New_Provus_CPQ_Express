import { LightningElement, track, wire, api } from 'lwc';
import USER_ID from '@salesforce/user/Id';
import createQuote from '@salesforce/apex/QuoteController.createQuoteWithLines';
import getAccounts from '@salesforce/apex/AccountController.getAccounts';
import getQuoteLineItems from '@salesforce/apex/QuoteController.getQuoteLineItems';
import getQuoteDetails from '@salesforce/apex/QuoteController.getQuoteDetails';
import generateQuotePDF from '@salesforce/apex/QuoteController.generateQuotePDF';
import getGeneratedPDFs from '@salesforce/apex/QuoteController.getGeneratedPDFs';
import deleteQuoteDocument from '@salesforce/apex/QuoteController.deleteQuoteDocument';
import getQuoteContacts from '@salesforce/apex/QuoteController.getQuoteContacts';
import sendQuoteEmail from '@salesforce/apex/QuoteController.sendQuoteEmail';
import getUserPersona from '@salesforce/apex/UserManagerController.getUserPersona';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import QuoteItemSelector from 'c/quoteItemSelector';
import LightningConfirm from 'lightning/confirm';
// Approval Workflow
import submitForApproval from '@salesforce/apex/ApprovalController.submitForApproval';
import approveQuote from '@salesforce/apex/ApprovalController.approveQuote';
import rejectQuote from '@salesforce/apex/ApprovalController.rejectQuote';
import recallQuote from '@salesforce/apex/ApprovalController.recallQuote';
import getApprovalHistory from '@salesforce/apex/ApprovalController.getApprovalHistory';

// Persona-based Security (Custom Permissions)
import CAN_APPROVE from '@salesforce/customPermission/Can_Approve_Quote';
import CAN_EDIT_DISCOUNT from '@salesforce/customPermission/Can_Edit_Discount';
import CAN_SUBMIT from '@salesforce/customPermission/Can_Submit_Quote';
import CAN_VIEW_MARGIN from '@salesforce/customPermission/Can_View_Margin';

export default class QuoteCreator extends NavigationMixin(LightningElement) {
    _quoteId;
    @api 
    get quoteId() { 
        return this._quoteId; 
    }
    set quoteId(value) {
        this._quoteId = value;
        if (value) {
            this.loadQuoteData(value);
        }
    }

    @api initialQuoteData;
    @api enablementSettings = {
        showResources: true,
        showProducts: true,
        showAddons: true,
        productAsService: false
    };

    @track isCreatingQuote = false;

    @track quote = {
        Account__c: '',
        Quote_Name__c: '',
        Discount__c: 0
    };

    @track quoteLineItems = [];

    // Approval Workflow State
    @track approvalHistory     = [];
    @track approvalComment     = '';
    @track isSubmitModalOpen   = false;
    @track isApproveModalOpen  = false;
    @track isRejectModalOpen   = false;
    @track isRecallModalOpen   = false;
    @track isApprovalLoading   = false;
    @track persona              = 'User';

    // Phase Renaming State
    @track editingPhaseName     = '';
    @track phaseRenameValue     = '';

    @track additionalEmailRecipients = '';
    
    @wire(getUserPersona)
    wiredPersona({ error, data }) {
        if (data) {
            this.persona = data;
        } else if (error) {
            console.error('Error fetching persona:', error);
        }
    }

    get isAdmin() {
        return this.persona === 'Admin';
    }

    // Security State
    get permissions() {
        return {
            canApprove: CAN_APPROVE || this.isAdmin,
            canEditDiscount: CAN_EDIT_DISCOUNT || this.isAdmin,
            canSubmit: CAN_SUBMIT || this.isAdmin,
            canViewMargin: true
        };
    }

    get processedQuoteLineItems() {
        return this.quoteLineItems.map(item => ({
            ...item,
            canShowDuration: item.isResourceRole || this.enablementSettings.productAsService
        }));
    }

    // ─── Billing Time Defaults ────────────────────────────────────────────────
    // KEYS must exactly match the Billing__c picklist API names in Salesforce:
    //   Each | Hour | Day | Week | Month | Quater | License
    // (Note: 'Quater' is a typo in the org picklist — kept intentionally)
    BILLING_HOURS_MAP = {
        'Hour':   1,
        'Day':    8,
        'Week':   40,
        'Month':  160,
        'Quater': 480
    };

    getBillingMultiplier(billingUnit) {
        if (!billingUnit) return 1;
        return this.BILLING_HOURS_MAP[billingUnit] || 1;
    }

    // Returns the effective unit price for a line item using billing multiplier for Resource Roles
    getEffectiveUnitPrice(item, rate) {
        if (item.Line_Item_Type__c === 'Resource Role') {
            return (rate || 0) * this.getBillingMultiplier(item.billingUnit || item.Billing__c);
        }
        return rate || 0;
    }

    // ─── Quote Time Period → Billing Unit Mapping ────────────────────────────────
    // Maps Quote.Time_Period__c picklist values → exact Billing__c API names
    TIME_PERIOD_TO_BILLING_UNIT = {
        'Days':    'Day',
        'Weeks':   'Week',
        'Months':  'Month',
        'Quaters': 'Quater'   // Matches org typo exactly
    };

    // Derives the billing unit from the quote’s time period setting
    getQuoteBillingUnit() {
        const period = this.quote?.Time_Period__c;
        return this.TIME_PERIOD_TO_BILLING_UNIT[period] || 'Month';
    }

    accountOptions = [];

    connectedCallback() {
        if (this.initialQuoteData) {
            this.quote = { ...this.initialQuoteData };
        }
        if (this.quoteId) {
            this.loadQuoteData(this.quoteId);
        }
    }

    async loadQuoteData(quoteId) {
        // Ensure the ID is synced to our quote object for subsequent saves
        this.quote.Id = quoteId;
        try {
            // 1. Fetch Full Quote Record (to get Dates, Time Period, etc.)
            // We load this first so Line Items can correctly identify their billing multipliers/units
            const quoteRecord = await getQuoteDetails({ quoteId });
            if (quoteRecord) {
                this.quote = { ...this.quote, ...quoteRecord };
            }

            // 2. Fetch Line Items
            const items = await getQuoteLineItems({ quoteId });
            if (items) {
                this.quoteLineItems = items.map(item => {
                    const formattedStart = item.startDate ? new Date(item.startDate).toLocaleDateString('en-US', { day: 'numeric', month: 'short', year: 'numeric' }) : 'NA';
                    const formattedEnd = item.endDate ? new Date(item.endDate).toLocaleDateString('en-US', { day: 'numeric', month: 'short', year: 'numeric' }) : 'NA';
                    const unitLabel = (item.billingUnit?.toLowerCase() === 'hour') ? 'Hour(s)' : 'Item(s)';
                    
                    const uPrice = item.Unit_Price__c || 0;
                    const uCost  = item.Unit_Cost__c || 0;
                    
                    // Display Unit: Resource Roles always follow the Quote's Time Period
                    // Calculation Unit: Use the record's stored unit to correctly de-scale to Hourly
                    const displayUnit = (item.Line_Item_Type__c === 'Resource Role') ? this.getQuoteBillingUnit() : (item.billingUnit || item.Billing__c || 'Each');
                    const storedUnit  = item.billingUnit || item.Billing__c || 'Each';
                    const multiplier  = this.getBillingMultiplier(storedUnit);

                    return {
                        ...item,
                        id: item.Id || item.id,
                        rowId: item.Id || item.id,
                        phase: item.Phase__c || 'Default',
                        
                        // Pricing properties
                        Unit_Price__c: uPrice,
                        Unit_Cost__c:  uCost,
                        unitPrice:     uPrice, 
                        unitCost:      uCost,  
                        totalPrice:    item.totalPrice || item.Total__c || 0,
                        
                        // De-scale effective values back to Hourly Base values using the STORED scale
                        rate:     item.rate || item.Base_Rate_Price__c || (item.Line_Item_Type__c === 'Resource Role' ? (uPrice / multiplier) : uPrice),
                        baseCost: item.Base_Rate_Cost__c || (item.Line_Item_Type__c === 'Resource Role' ? (uCost / multiplier) : uCost),
                        
                        startDate: item.startDate || item.Start_Date__c,
                        endDate:   item.endDate || item.End_Date__c,
                        billingUnit: displayUnit,
                        Duration__c: item.Duration__c || 1,
                        isResourceRole: (item.Line_Item_Type__c === 'Resource Role'),
                        
                        displayStartDate: formattedStart,
                        displayEndDate: formattedEnd,
                        billingUnitLabel: unitLabel,
                        quantityFormatted: `${item.Quantity__c || 0} ${unitLabel}`
                    };
                });

                // Update phases list from existing items
                const existingPhases = [...new Set(this.quoteLineItems.map(i => i.phase))];
                if (existingPhases.length > 0) {
                    this.phases = existingPhases.includes('Default') ? existingPhases : ['Default', ...existingPhases];
                }
            }

        } catch (error) {
            console.error('Error loading quote data:', error);
        }

        // 3. Fetch Approval History
        if (quoteId) {
            await this.loadApprovalHistory(quoteId);
        }
    }

    async loadApprovalHistory(quoteId) {
        try {
            const history = await getApprovalHistory({ quoteId });
            this.approvalHistory = (history || []).map(entry => {
                // Compute relative time client-side
                const actedAt = entry.actedAt ? new Date(entry.actedAt) : null;
                const relative = actedAt ? this.getRelativeTime(actedAt) : '';
                return { ...entry, relativeTime: relative };
            });
        } catch (error) {
            console.error('Error loading approval history:', error);
        }
    }

    phases = ['Default'];
    activePhase = 'Default';
    collapsedPhases = [];
    rowCounter = 0;
    @track generatedFiles = [];
    @track isGeneratingPDF = false;
    documentNotes = '';
    wiredFilesResult;

    // Email Modal State
    @track isEmailModalOpen = false;
    @track accountContacts = [];
    @track selectedContactIds = [];
    @track emailSubject = '';
    @track emailBody = '';
    @track isSendingEmail = false;
    @track selectedFileName = '';
    @track selectedVersionId = '';

    // 🔹 Load Data
    @wire(getAccounts)
    wiredAccounts({ data }) {
        if (data) {
            this.accountOptions = data.map(acc => ({
                label: acc.Name,
                value: acc.Id
            }));
        }
    }

    @wire(getGeneratedPDFs, { quoteId: '$quoteId' })
    wiredFiles(result) {
        this.wiredFilesResult = result;
        if (result.data) {
            this.generatedFiles = result.data;
        } else if (result.error) {
            console.error('Error fetching PDFs:', result.error);
        }
    }

    get processedFiles() {
        if (!this.generatedFiles) return [];
        return this.generatedFiles.map((file, idx) => {
            const isLatest = idx === 0;
            return {
                ...file,
                index: this.generatedFiles.length - idx,
                isLatest: isLatest,
                relativeTime: this.getRelativeTime(new Date(file.createdDate)),
                versionClass: `version-badge ${isLatest ? 'version-latest' : 'version-older'}`
            };
        });
    }

    getRelativeTime(date) {
        const diff = new Date() - date;
        const seconds = Math.floor(diff / 1000);
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        const days = Math.floor(hours / 24);

        if (days > 0) return days === 1 ? 'yesterday' : `${days} days ago`;
        if (hours > 0) return `${hours}h ago`;
        if (minutes > 0) return `${minutes}m ago`;
        return 'just now';
    }

    get today() {
        return new Date().toISOString().split('T')[0];
    }

    get displayName() {
        return this.quote.Quote_Name__c || this.quote.Name || 'New Quote';
    }

    get formattedStartDate() {
        if (!this.quote.Start_Date__c) return 'NA';
        return new Date(this.quote.Start_Date__c).toLocaleDateString('en-US', { day: 'numeric', month: 'short', year: 'numeric' });
    }

    get formattedEndDate() {
        if (!this.quote.End_Date__c) return 'NA';
        return new Date(this.quote.End_Date__c).toLocaleDateString('en-US', { day: 'numeric', month: 'short', year: 'numeric' });
    }

    // 🔹 Handlers
    handleAccountChange(e) {
        this.quote.Account__c = e.detail.value;
    }

    handleNotesChange(e) {
        this.documentNotes = e.detail.value;
    }

    handleChange(e) {
        this.quote[e.target.dataset.field] = e.target.value;
    }

    // 🔹 New Quote Button
    startNewQuote() {
        this.isCreatingQuote = true;
        this.reset();
    }

    async openQuoteItemSelector() {
        const result = await QuoteItemSelector.open({
            size: 'large',
            enablementSettings: this.enablementSettings
        });
        
        if (result && result.length > 0) {
            // Pre-compute the quote-level date display strings so new rows show dates immediately
            const quoteStart = this.quote.Start_Date__c || null;
            const quoteEnd   = this.quote.End_Date__c   || null;
            const dateOptions = { day: 'numeric', month: 'short', year: 'numeric' };
            const formattedStart = quoteStart ? new Date(quoteStart).toLocaleDateString('en-US', dateOptions) : 'NA';
            const formattedEnd   = quoteEnd   ? new Date(quoteEnd).toLocaleDateString('en-US', dateOptions)   : 'NA';

                const newItems = result.map(catItem => {
                const uniqueId = `new_row_${++this.rowCounter}_${Date.now()}`;

                // For Resource Roles: billing unit comes from the QUOTE's Time Period, not the resource
                // This ensures Duration label and multiplier always match the quote context
                const effectiveBillingUnit = catItem.type === 'Resource Role'
                    ? this.getQuoteBillingUnit()
                    : (catItem.billingUnit || 'Each');

                const billingUnitLabel = (effectiveBillingUnit?.toLowerCase() === 'hour' || effectiveBillingUnit?.toLowerCase() === 'hourly')
                    ? 'Hour(s)' : 'Item(s)';
                
                // Apply billing period multiplier for Resource Roles
                const billingMultiplier = catItem.type === 'Resource Role'
                    ? this.getBillingMultiplier(effectiveBillingUnit)
                    : 1;
                const effectiveUnitPrice = (catItem.rate || 0) * billingMultiplier;
                const effectiveUnitCost  = (catItem.cost || 0) * billingMultiplier;

                return {
                    id: uniqueId,
                    rowId: uniqueId,
                    Line_Item_Type__c: catItem.type,
                    Inventory__c: catItem.type !== 'Resource Role' ? catItem.id : null,
                    Resource_Role__c: catItem.type === 'Resource Role' ? catItem.id : null,
                    Quantity__c: 1,
                    Duration__c: 1,    // Default: 1 billing period
                    Unit_Price__c: effectiveUnitPrice,
                    Unit_Cost__c: effectiveUnitCost,
                    baseCost: catItem.cost || 0, // Store original hourly cost
                    rate: catItem.rate || 0,     // Store original hourly rate
                    Billing__c: effectiveBillingUnit,
                    Phase__c: this.activePhase,
                    phase: this.activePhase,
                    isResourceRole: catItem.type === 'Resource Role',

                    // Default line-item dates to the quote's header dates
                    startDate: quoteStart,
                    endDate: quoteEnd,
                    Start_Date__c: quoteStart,
                    End_Date__c: quoteEnd,
                    displayStartDate: formattedStart,
                    displayEndDate: formattedEnd,

                    // Display properties for Datatable
                    name: catItem.name,
                    icon: catItem.icon,
                    billingUnit: effectiveBillingUnit,  // Quote-driven period, NOT resource's own unit
                    billingUnitLabel: billingUnitLabel,
                    quantityFormatted: `1 ${billingUnitLabel}`,
                    rate: catItem.rate,             // Store the BASE hourly rate
                    unitPrice: effectiveUnitPrice,  // Effective price per billing period
                    totalPrice: effectiveUnitPrice, // Qty=1, Duration=1
                    Discount__c: 0,
                    isEditingDiscount: false,
                    isEditingRate: false,
                    isEditingDuration: false
                };
            });
            this.quoteLineItems = [...this.quoteLineItems, ...newItems];
        }
    }

    handleAddPhase() {
        // Auto-generate a unique phase name
        let index = this.phases.length;
        let newName = `Phase ${index + 1}`;
        
        // Ensure name is unique just in case user previously named one "Phase X"
        while (this.phases.includes(newName)) {
            index++;
            newName = `Phase ${index + 1}`;
        }

        this.phases = [...this.phases, newName];
        this.activePhase = newName;
    }

    handleStartPhaseRename(e) {
        if (this.isReadOnly) return;
        const phase = e.currentTarget.dataset.phase;
        if (phase === 'Default') return; // Protect Default phase from renaming if desired, or allow it
        
        this.editingPhaseName = phase;
        this.phaseRenameValue = phase;
    }

    handlePhaseRenameChange(e) {
        this.phaseRenameValue = e.target.value;
    }

    handlePhaseRenameKeyUp(e) {
        if (e.key === 'Enter') {
            this.handleFinishPhaseRename();
        } else if (e.key === 'Escape') {
            this.editingPhaseName = '';
            this.phaseRenameValue = '';
        }
    }

    handleFinishPhaseRename() {
        const oldName = this.editingPhaseName;
        const newName = this.phaseRenameValue?.trim();
        
        if (!newName || oldName === newName) {
            this.editingPhaseName = '';
            return;
        }

        if (this.phases.includes(newName) && oldName !== newName) {
            this.showToast('Warning', 'A phase with this name already exists.', 'warning');
            return;
        }

        // 1. Update the phases array head
        this.phases = this.phases.map(p => p === oldName ? newName : p);
        
        // 2. Cascade rename to all line items currently assigned to this phase
        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.phase === oldName || item.Phase__c === oldName) {
                return { ...item, phase: newName, Phase__c: newName };
            }
            return item;
        });

        // 3. Update active targeting if needed
        if (this.activePhase === oldName) {
            this.activePhase = newName;
        }

        // 4. Update collapsed tracking if needed
        if (this.collapsedPhases.includes(oldName)) {
            this.collapsedPhases = this.collapsedPhases.map(p => p === oldName ? newName : p);
        }

        this.editingPhaseName = '';
        this.phaseRenameValue = '';
    }

    handleSetTargetPhase(e) {
        this.activePhase = e.currentTarget.dataset.phase;
    }

    removeLineItem(e) {
        const itemId = e.currentTarget.dataset.id;
        this.quoteLineItems = this.quoteLineItems.filter(item => item.rowId !== itemId);
    }

    togglePhase(e) {
        // Stop bubbling so it doesn't trigger setTarget
        e.stopPropagation();
        const phase = e.currentTarget.dataset.phase;
        if (this.collapsedPhases.includes(phase)) {
            this.collapsedPhases = this.collapsedPhases.filter(p => p !== phase);
        } else {
            this.collapsedPhases = [...this.collapsedPhases, phase];
        }
    }

    handleMoveToPhase(e) {
        const itemId = e.currentTarget.dataset.id;
        const newPhase = e.detail.value;
        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.rowId === itemId) {
                return { ...item, phase: newPhase, Phase__c: newPhase };
            }
            return item;
        });
    }

    handleStartDateChange(e) {
        const itemId = e.target.dataset.id;
        const newDate = e.target.value;

        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.rowId === itemId) {
                return { 
                    ...item, 
                    startDate: newDate,
                    displayStartDate: newDate ? new Date(newDate).toLocaleDateString('en-US', { day: 'numeric', month: 'short', year: 'numeric' }) : 'NA'
                };
            }
            return item;
        });
    }

    handleQuantityChange(e) {
        const itemId = e.target.dataset.id;
        const newQty = parseFloat(e.target.value) || 0;

        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.rowId === itemId) {
                const discount = item.Discount__c || 0;
                const duration = item.Duration__c || 1;
                const effectiveUnitPrice = item.unitPrice || 0;
                // Price includes duration ONLY for Resource Roles
                const subTotal = item.isResourceRole ? (newQty * duration * effectiveUnitPrice) : (newQty * effectiveUnitPrice);
                const updatedPrice = subTotal * (1 - (discount / 100));
                
                return { 
                    ...item, 
                    Quantity__c: newQty,
                    totalPrice: updatedPrice,
                    quantityFormatted: `${newQty} ${item.billingUnitLabel}`
                };
            }
            return item;
        });
    }

    handleDurationChange(e) {
        const itemId = e.target.dataset.id;
        const newDuration = parseFloat(e.target.value) || 1;

        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.rowId === itemId) {
                const discount = item.Discount__c || 0;
                const qty = item.Quantity__c || 1;
                const effectiveUnitPrice = item.unitPrice || 0;
                // Price includes duration ONLY for Resource Roles
                const subTotal = item.isResourceRole ? (qty * newDuration * effectiveUnitPrice) : (qty * effectiveUnitPrice);
                const updatedPrice = subTotal * (1 - (discount / 100));
                
                return { 
                    ...item, 
                    Duration__c: newDuration,
                    totalPrice: updatedPrice
                };
            }
            return item;
        });
    }

    handleDiscountChange(e) {
        const itemId = e.target.dataset.id;
        const newDiscount = parseFloat(e.target.value) || 0;

        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.rowId === itemId) {
                const duration = item.Duration__c || 1;
                // Price includes duration ONLY for Resource Roles
                const multiplier = item.isResourceRole ? duration : 1;
                const subTotal = (item.Quantity__c || 0) * multiplier * (item.unitPrice || 0);
                const updatedPrice = subTotal * (1 - (newDiscount / 100));
                
                return { 
                    ...item, 
                    Discount__c: newDiscount,
                    totalPrice: updatedPrice 
                };
            }
            return item;
        });
    }

    handleRateChange(e) {
        const itemId = e.target.dataset.id;
        const newRate = parseFloat(e.target.value) || 0;

        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.rowId === itemId) {
                const discount = item.Discount__c || 0;
                const duration = item.Duration__c || 1;
                const newUnitPrice = this.getEffectiveUnitPrice(item, newRate);
                // Price includes duration ONLY for Resource Roles
                const multiplier = item.isResourceRole ? duration : 1;
                const subTotal = (item.Quantity__c || 0) * multiplier * newUnitPrice;
                const updatedPrice = subTotal * (1 - (discount / 100));
                
                return { 
                    ...item, 
                    rate: newRate,
                    unitPrice: newUnitPrice,
                    Unit_Price__c: newUnitPrice,
                    totalPrice: updatedPrice 
                };
            }
            return item;
        });
    }

    // 🔹 Inline Editing Handlers
    handleEditCell(e) {
        const itemId = e.currentTarget.dataset.id;
        const field = e.currentTarget.dataset.field;

        this.quoteLineItems = this.quoteLineItems.map(item => {
            if (item.rowId === itemId) {
                return {
                    ...item,
                    isEditingQuantity: field === 'Quantity__c',
                    isEditingDuration: field === 'Duration__c',
                    isEditingStartDate: field === 'startDate',
                    isEditingDiscount: field === 'Discount__c',
                    isEditingRate: field === 'rate'
                };
            }
            return { ...item, isEditingQuantity: false, isEditingDuration: false, isEditingStartDate: false, isEditingDiscount: false, isEditingRate: false };
        });
    }

    handleEditKeyUp(e) {
        if (e.key === 'Enter' || e.key === 'Escape') {
            this.handleCellBlur();
        }
    }

    handleInputFocus(e) {
        // Clear the field so user can type immediately
        e.target.value = '';
    }

    handleCellBlur() {
        // Clear all editing states
        this.quoteLineItems = this.quoteLineItems.map(item => ({
            ...item,
            isEditingQuantity: false,
            isEditingDuration: false,
            isEditingStartDate: false,
            isEditingDiscount: false,
            isEditingRate: false
        }));
    }

    // 🔥 Summary Tab Aggregations
    get laborStats() { return this.getStatsByType('Resource Role'); }
    get productStats() { return this.getStatsByType('Product'); }
    get addOnStats() { return this.getStatsByType('Add-Ons'); }

    getStatsByType(type) {
        if (type === 'Resource Role' && !this.enablementSettings.showResources) return { revenue: 0, cost: 0, margin: 0, marginPercent: 0, count: 0, hasData: false };
        if (type === 'Product' && !this.enablementSettings.showProducts) return { revenue: 0, cost: 0, margin: 0, marginPercent: 0, count: 0, hasData: false };
        if (type === 'Add-Ons' && !this.enablementSettings.showAddons) return { revenue: 0, cost: 0, margin: 0, marginPercent: 0, count: 0, hasData: false };

        const items = this.quoteLineItems.filter(i => i.Line_Item_Type__c === type);
        const revenue = items.reduce((sum, i) => sum + (i.totalPrice || 0), 0);
        // Cost includes duration ONLY for Resource Roles
        const cost = items.reduce((sum, i) => sum + ((i.Quantity__c || 0) * (i.isResourceRole ? (i.Duration__c || 1) : 1) * (i.Unit_Cost__c || 0)), 0);
        const margin = revenue - cost;
        const marginPercent = revenue > 0 ? ((margin / revenue) * 100).toFixed(2) : '0.00';
        
        return {
            revenue,
            cost,
            margin,
            marginPercent,
            count: items.length,
            hasData: items.length > 0
        };
    }

    // Charts: Cost vs Margin Breakdown
    get chartData() {
        const stats = [];
        if (this.enablementSettings.showResources) stats.push({ label: 'Labor', ...this.laborStats, color: '#3b82f6' });
        if (this.enablementSettings.showProducts) stats.push({ label: 'Products', ...this.productStats, color: '#10b981' });
        if (this.enablementSettings.showAddons) stats.push({ label: 'Add-ons', ...this.addOnStats, color: '#8b5cf6' });

        // Find max value to scale the charts
        const itemsWithMetrics = stats.filter(s => s.hasData || s.revenue > 0);
        const maxVal = Math.max(...stats.map(s => Math.max(s.cost, s.margin)), 1000);

        return stats.map(s => ({
            ...s,
            costHeight: `height: ${(s.cost / maxVal) * 100}%;`,
            marginHeight: `height: ${(s.margin / maxVal) * 100}%;`,
            marginClass: `bar ${s.margin >= 0 ? 'bar-margin-positive' : 'bar-margin-negative'}`,
            formattedCost: new Intl.NumberFormat('en-US', { style: 'currency', currency: 'INR' }).format(s.cost),
            formattedMargin: new Intl.NumberFormat('en-US', { style: 'currency', currency: 'INR' }).format(s.margin)
        }));
    }

    get accountName() {
        const option = this.accountOptions.find(opt => opt.value === this.quote.Account__c);
        return option ? option.label : 'N/A';
    }

    get groupedLineItems() {
        return this.phases.map(phaseName => {
            const phaseItems = this.quoteLineItems
                .filter(i => (i.phase || 'Default') === phaseName)
                .map(item => ({
                    ...item,
                    canShowDuration: item.isResourceRole || this.enablementSettings.productAsService
                }));
            const subTotal = phaseItems.reduce((sum, i) => sum + (i.totalPrice || 0), 0);
            return {
                name: phaseName,
                items: phaseItems,
                hasItems: phaseItems.length > 0,
                total: subTotal,
                isActive: phaseName === this.activePhase,
                isCollapsed: this.collapsedPhases.includes(phaseName),
                isEditing: this.editingPhaseName === phaseName,
                chevronIcon: this.collapsedPhases.includes(phaseName) ? 'utility:chevronright' : 'utility:chevrondown',
                headerClass: `phase-header-row ${phaseName === this.activePhase ? 'phase-active' : ''} ${this.collapsedPhases.includes(phaseName) ? 'phase-collapsed' : ''}`,
                phaseOptions: this.phases.map(p => ({ label: p, value: p }))
            };
        });
    }

    get phaseStats() {
        return this.groupedLineItems.map(p => ({
            name: p.name,
            labor: p.items.filter(i => i.Line_Item_Type__c === 'Resource Role').reduce((sum, i) => sum + (i.totalPrice || 0), 0),
            products: p.items.filter(i => i.Line_Item_Type__c === 'Product').reduce((sum, i) => sum + (i.totalPrice || 0), 0),
            addOns: p.items.filter(i => i.Line_Item_Type__c === 'Add-Ons').reduce((sum, i) => sum + (i.totalPrice || 0), 0),
            total: p.total,
            count: p.items.length
        }));
    }

    // 🔹 Timeline Logic
    getComputedEndDate(item, defaultStartMs) {
        // For Resource Roles, the duration is the source of truth for the timeline bar
        // For other types (Products/Add-ons), we can respect a fixed end date if one exists
        if (item.endDate && item.Line_Item_Type__c !== 'Resource Role') return new Date(item.endDate);
        
        const iStart = item.startDate ? new Date(item.startDate) : new Date(defaultStartMs || Date.now());
        const duration = parseFloat(item.Duration__c) || 1;
        let days = 30; // default roughly to 1 month
        
        const bUnit = (item.billingUnit || 'Month').toLowerCase();
        if (bUnit.includes('week')) days = 7;
        else if (bUnit.includes('month')) days = 30;
        else if (bUnit.includes('quater') || bUnit.includes('quarter')) days = 90;
        else if (bUnit.includes('day')) days = 1;
        
        return new Date(iStart.getTime() + (duration * days * 24 * 60 * 60 * 1000));
    }

    get timelineConfig() {
        const items = this.quoteLineItems;
        let minDate, maxDate;

        if (items.length > 0) {
            const startDates = items.map(i => i.startDate ? new Date(i.startDate) : null).filter(d => d);
            minDate = startDates.length > 0 ? new Date(Math.min(...startDates)) : new Date();

            const endDates = items.map(i => this.getComputedEndDate(i, minDate.getTime()));
            maxDate = endDates.length > 0 ? new Date(Math.max(...endDates)) : new Date(minDate.getTime() + 180 * 24 * 60 * 60 * 1000);
        } else {
            minDate = new Date();
            maxDate = new Date(minDate.getTime() + 180 * 24 * 60 * 60 * 1000);
        }

        minDate.setDate(1); // Snap to start of month
        
        const months = [];
        let curr = new Date(minDate);
        // Ensure at least 6 months are shown
        while (curr <= maxDate || months.length < 6) {
            months.push({
                id: `${curr.getMonth()}-${curr.getFullYear()}`,
                label: curr.toLocaleDateString('en-US', { month: 'short' }),
                year: curr.getFullYear()
            });
            curr.setMonth(curr.getMonth() + 1);
        }

        const timelineStart = minDate.getTime();
        const timelineEnd = curr.getTime();
        const totalDuration = timelineEnd - timelineStart;

        return {
            start: timelineStart,
            end: timelineEnd,
            totalDuration,
            months
        };
    }

    get widthStyle() {
        const monthCount = this.timelineConfig.months.length;
        return `width: ${monthCount * 230}px;`; // Slightly wider for better spacing
    }

    handleAddMilestone() {
        this.showToast('Info', 'Milestone feature coming soon!', 'info');
    }

    get timelineData() {
        const config = this.timelineConfig;
        
        return this.groupedLineItems.map(phase => {
            return {
                ...phase,
                timelineItems: phase.items.map(item => {
                    const iStart = item.startDate ? new Date(item.startDate).getTime() : config.start;
                    const iEnd = this.getComputedEndDate(item, config.start).getTime();
                    
                    const left = ((iStart - config.start) / config.totalDuration) * 100;
                    const width = ((iEnd - iStart) / config.totalDuration) * 100;
                    
                    // Color coding
                    let colorClass = 'bar-role';
                    if (item.Line_Item_Type__c === 'Product') colorClass = 'bar-product';
                    if (item.Line_Item_Type__c === 'Add-Ons') colorClass = 'bar-addon';

                    return {
                        ...item,
                        barStyle: `left: ${left}%; width: ${width}%;`,
                        colorClass: `timeline-bar ${colorClass}`,
                        durationLabel: this.calculateDuration(iStart, iEnd)
                    };
                })
            };
        });
    }

    calculateDuration(start, end) {
        const diffDays = Math.ceil(Math.abs(end - start) / (1000 * 60 * 60 * 24));
        if (diffDays < 30) return `${diffDays} days`;
        const months = (diffDays / 30).toFixed(1);
        return `about ${months} month${months === '1.0' ? '' : 's'}`;
    }

    // 🔥 Calculations
    get productTotal() {
        // Products ignore duration for pricing
        return this.quoteLineItems.filter(i => i.Line_Item_Type__c === 'Product').reduce((sum, item) => sum + (item.Quantity__c || 0) * (item.Unit_Price__c || 0), 0);
    }

    get laborTotal() {
        return this.quoteLineItems.filter(i => i.Line_Item_Type__c === 'Resource Role').reduce((sum, item) => sum + (item.Quantity__c || 0) * (item.Duration__c || 1) * (item.Unit_Price__c || 0), 0);
    }

    get addOnTotal() {
        // Add-ons ignore duration for pricing
        return this.quoteLineItems.filter(i => i.Line_Item_Type__c === 'Add-Ons').reduce((sum, item) => sum + (item.Quantity__c || 0) * (item.Unit_Price__c || 0), 0);
    }

    get subTotal() {
        // Gross sum: Quantity * (Duration if Resource) * Base Price
        return this.quoteLineItems.reduce((sum, item) => sum + (item.Quantity__c || 0) * (item.isResourceRole ? (item.Duration__c || 1) : 1) * (item.Unit_Price__c || 0), 0);
    }

    get totalCost() {
        // Gross Cost: Quantity * (Duration if Resource) * Base Cost
        return this.quoteLineItems.reduce((sum, item) => sum + (item.Quantity__c || 0) * (item.isResourceRole ? (item.Duration__c || 1) : 1) * (item.Unit_Cost__c || 0), 0);
    }

    get marginAmount() {
        return this.total - this.totalCost;
    }

    get discountAmount() {
        return this.subTotal - this.total;
    }

    get effectiveDiscountPercent() {
        if (this.subTotal === 0) return '0.00';
        return (((this.subTotal - this.total) / this.subTotal) * 100).toFixed(2);
    }

    get netMarginPercent() {
        if (this.total === 0) return '0.00';
        const margin = ((this.total - this.totalCost) / this.total) * 100;
        return margin.toFixed(2);
    }

    get total() {
        // Net sum of line item totals — each totalPrice already has per-item discounts applied.
        // Discount__c on the Quote is now a computed read-only field (stored as %)
        // so we must NOT re-apply it here.
        return this.quoteLineItems.reduce((sum, item) => sum + (item.totalPrice || 0), 0);
    }

    // 🔹 Get all line items combined (cleaned up for apex)
    get allLineItems() {
        return this.quoteLineItems.map(i => {
            return {
                Line_Item_Type__c: i.Line_Item_Type__c,
                Inventory__c: i.Inventory__c,
                Resource_Role__c: i.Resource_Role__c,
                Quantity__c: Number(i.Quantity__c || 0),
                Duration__c: Number(i.Duration__c || 1),
                Unit_Price__c: Number(i.unitPrice ?? i.Unit_Price__c ?? 0),
                Unit_Cost__c: Number(i.unitCost ?? i.Unit_Cost__c ?? 0),
                Billing__c: i.billingUnit || i.Billing__c,
                Start_Date__c: i.startDate || i.Start_Date__c,
                Discount__c: Number(i.Discount__c || 0),
                Base_Rate_Price__c: Number(i.rate ?? i.Base_Rate_Price__c ?? 0),
                Base_Rate_Cost__c: Number(i.baseCost ?? i.Unit_Cost__c ?? 0),
                Phase__c: i.phase || i.Phase__c || 'Default'
            };
        });
    }

    // 🔥 Save
    handleSave() {
        // 🔹 1. Visual Validation Check (blocks past dates, etc.)
        const allValid = [...this.template.querySelectorAll('lightning-input')]
            .reduce((validSoFar, inputCmp) => {
                inputCmp.reportValidity();
                return validSoFar && inputCmp.checkValidity();
            }, true);

        if (!allValid) {
            this.showToast('Error', 'Please fix the errors on the page before saving', 'error');
            return;
        }

        if (!this.quote.Account__c) {
            this.showToast('Error', 'Account is required', 'error');
            return;
        }

        if (this.allLineItems.length === 0) {
            this.showToast('Error', 'Please add at least one product, resource, or add-on', 'error');
            return;
        }

        const request = {
            quote: this.quote,
            lineItems: this.allLineItems
        };

        createQuote({ requestJson: JSON.stringify(request) })
            .then((resultId) => {
                // Setting this.quoteId triggers the @api setter which calls loadQuoteData automatically.
                // DO NOT call loadQuoteData again — a second concurrent async fetch creates a
                // race condition where the first (stale/empty) response overwrites the fresh one.
                this.quoteId = resultId;
                
                this.showToast('Success', 'Quote saved successfully', 'success');
                // Notify shell that data changed so lists can refresh
                this.dispatchEvent(new CustomEvent('quotesaved'));
            })
            .catch(error => {
                this.showToast('Error', error.body.message, 'error');
                console.error(error);
            });
    }

    async handleGeneratePDF() {
        if (!this.quoteId) {
            this.showToast('Error', 'Please save the quote first to generate a professional document', 'error');
            return;
        }

        this.isGeneratingPDF = true;
        try {
            await generateQuotePDF({ 
                quoteId: this.quoteId, 
                notes: this.documentNotes 
            });
            this.showToast('Success', 'Quote PDF generated and added to record history', 'success');
            this.documentNotes = ''; // Clear notes after generation

            // Primary: invalidate the @wire cache so the wired handler re-fires
            await refreshApex(this.wiredFilesResult);

            // Fallback: if wiredFilesResult was in an error state (e.g. from a prior page load
            // before the cacheable fix), refreshApex won't re-fetch — load imperatively instead.
            if (!this.generatedFiles || this.generatedFiles.length === 0) {
                const fresh = await getGeneratedPDFs({ quoteId: this.quoteId });
                if (fresh) this.generatedFiles = fresh;
            }
        } catch (error) {
            this.showToast('Error', error.body?.message || 'Failed to generate document', 'error');
            console.error(error);
        } finally {
            this.isGeneratingPDF = false;
        }
    }

    handleViewFile(e) {
        const fileId = e.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: fileId,
                objectApiName: 'ContentDocument',
                actionName: 'view'
            }
        });
    }

    async handleDeleteFile(e) {
        const docId = e.currentTarget.dataset.id;
        
        const result = await LightningConfirm.open({
            message: 'Are you sure you want to delete this document version? This action cannot be undone.',
            variant: 'headerless',
            label: 'Delete Document',
            theme: 'error'
        });

        if (result) {
            try {
                await deleteQuoteDocument({ documentId: docId });
                this.showToast('Deleted', 'Document version removed successfully', 'success');
                await refreshApex(this.wiredFilesResult);
            } catch (error) {
                this.showToast('Error', 'Failed to delete document', 'error');
            }
        }
    }

    async handleClearAll() {
        if (this.quoteLineItems.length === 0) return;

        const result = await LightningConfirm.open({
            message: 'Are you sure you want to remove all line items from this quote? This will clear your current workbench but will not affect the record until you click Save.',
            variant: 'headerless',
            label: 'Clear Workbench',
            theme: 'warning'
        });

        if (result) {
            this.quoteLineItems = [];
            this.showToast('Cleared', 'All line items removed from workbench', 'info');
        }
    }

    cancelQuote() {
        this.isCreatingQuote = false;
        this.reset();
    }

    reset() {
        this.quote = { Account__c: '', Quote_Name__c: '', Discount__c: 0 };
        this.quoteLineItems = [];
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
    // --- Email Modal Handlers ---

    async handleOpenEmailModal(event) {
        const fileId = event.target.dataset.id;
        this.selectedVersionId = event.target.dataset.versionid;
        
        // Find filename from local state
        const file = this.generatedFiles.find(f => f.id === fileId);
        this.selectedFileName = file ? file.title : 'Proposal.pdf';
        
        // Defaults
        this.emailSubject = `Proposal Revision: ${this.selectedFileName}`;
        this.emailBody = `Hello,\n\nPlease find the attached proposal revision (${this.selectedFileName}) for your review.\n\nBest regards,\n${this.quote.Account__r ? this.quote.Account__r.Name : 'Team'}`;
        
        try {
            this.accountContacts = await getQuoteContacts({ quoteId: this.quoteId });
            this.selectedContactIds = [];
            this.isEmailModalOpen = true;
        } catch (error) {
            console.error('Error fetching contacts:', error);
            this.showToast('Error', 'Failed to fetch contacts.', 'error');
        }
    }

    handleCloseEmailModal() {
        this.isEmailModalOpen = false;
        this.selectedContactIds = [];
    }

    handleContactToggle(event) {
        const contactId = event.target.dataset.id;
        if (event.detail.checked) {
            this.selectedContactIds.push(contactId);
        } else {
            this.selectedContactIds = this.selectedContactIds.filter(id => id !== contactId);
        }
    }

    handleSubjectChange(event) {
        this.emailSubject = event.detail.value;
    }

    handleBodyChange(event) {
        this.emailBody = event.detail.value;
    }

    handleAdditionalEmailChange(event) {
        this.additionalEmailRecipients = event.detail.value;
    }

    handleViewAccount() {
        if (this.quote && this.quote.Account__c) {
            this.dispatchEvent(new CustomEvent('viewaccount', {
                detail: { accountId: this.quote.Account__c }
            }));
        }
    }

    async handleSendEmail() {
        if (this.selectedContactIds.length === 0 && !this.additionalEmailRecipients?.trim()) {
            this.showToast('Warning', 'Please select a contact or enter an additional email address.', 'warning');
            return;
        }

        this.isSendingEmail = true;
        try {
            await sendQuoteEmail({
                contentVersionId: this.selectedVersionId,
                quoteId: this.quoteId,
                contactIds: this.selectedContactIds,
                manualEmails: this.additionalEmailRecipients,
                subject: this.emailSubject,
                body: this.emailBody
            });
            this.showToast('Success', 'Email sent successfully!', 'success');
            this.handleCloseEmailModal();
        } catch (error) {
            console.error('Error sending email:', error);
            this.showToast('Error', error.body?.message || 'Failed to send email.', 'error');
        } finally {
            this.isSendingEmail = false;
        }
    }

    // ─── Approval Workflow Getters ────────────────────────────────────────────
    get isDraft()            { return !this.quote.Status__c || this.quote.Status__c === 'Draft'; }
    get isInReview()         { return this.quote.Status__c === 'In Review'; }
    get isApproved()         { return this.quote.Status__c === 'Approved'; }
    get isRejected()         { return this.quote.Status__c === 'Rejected'; }
    get canSubmit()          { return this.isDraft || this.isRejected; }
    get isReadOnly()         { 
        const status = this.quote.Status__c;
        const lockedStatuses = ['Approved', 'Closed Won', 'Closed Lost'];
        if (lockedStatuses.includes(status)) return true;
        
        // Users cannot edit quotes while they are in review
        if (this.persona === 'User' && status === 'In Review') return true;
        
        return false;
    }
    get isEditable()         { return !this.isReadOnly; }
    get hasApprovalHistory() { return this.approvalHistory && this.approvalHistory.length > 0; }

    get isQuoteCreator()     { return this.quote?.CreatedById === USER_ID; }
    get isManager()          { return this.persona === 'Manager'; }

    get showSubmitButton() {
        // Only Users (non-Managers) submit for approval. 
        // Managers approve directly even from Draft.
        return this.canSubmit && !this.isManager && this.permissions.canSubmit;
    }

    get showApproveButton() {
        // Managers/Admins can approve if In Review OR if they are a Manager on their own Draft
        if (!this.permissions.canApprove) return false;
        if (this.isInReview) return true;
        if (this.isManager && (this.isDraft || this.isRejected)) return true;
        return false;
    }

    get showRejectButton() {
        // Can only reject if In Review, and NOT the creator (Managers don't reject their own work)
        if (!this.permissions.canApprove || !this.isInReview) return false;
        return !this.isQuoteCreator;
    }

    get showClearAllButton() {
        // Clear All is a 'User' productivity tool; Managers/Admins should use standard editing
        return this.isEditable && !this.isManager;
    }

    get statusBadgeClass() {
        const map = {
            'Draft':        'badge-status badge-draft',
            'In Review':    'badge-status badge-in-review',
            'Approved':     'badge-status badge-approved',
            'Rejected':     'badge-status badge-rejected',
            'Closed Won':   'badge-status badge-closed-won',
            'Closed Lost':  'badge-status badge-closed-lost'
        };
        return map[this.quote.Status__c] || 'badge-status badge-draft';
    }

    // ─── Approval Workflow Handlers ───────────────────────────────────────────
    handleOpenSubmitModal()  { 
        if (!this.quoteLineItems || this.quoteLineItems.length === 0) {
            this.showToast('Warning', 'You must add at least one line item before submitting for approval.', 'warning');
            return;
        }
        this.approvalComment = ''; 
        this.isSubmitModalOpen  = true; 
    }
    handleOpenApproveModal() { 
        if (!this.quoteLineItems || this.quoteLineItems.length === 0) {
            this.showToast('Warning', 'You must add at least one line item before approving.', 'warning');
            return;
        }
        this.approvalComment = ''; 
        this.isApproveModalOpen = true; 
    }
    handleOpenRejectModal()  { this.approvalComment = ''; this.isRejectModalOpen  = true; }
    handleOpenRecallModal()  { this.approvalComment = ''; this.isRecallModalOpen  = true; }

    handleApprovalCommentChange(e) { this.approvalComment = e.target.value; }

    closeAllApprovalModals() {
        this.isSubmitModalOpen  = false;
        this.isApproveModalOpen = false;
        this.isRejectModalOpen  = false;
        this.isRecallModalOpen  = false;
    }

    async handleSubmitForApproval() {
        this.isApprovalLoading = true;
        try {
            await submitForApproval({ quoteId: this.quoteId, comments: this.approvalComment });
            this.quote = { ...this.quote, Status__c: 'In Review' };
            await this.loadApprovalHistory(this.quoteId);
            this.closeAllApprovalModals();
            this.showToast('Success', 'Quote submitted for approval successfully', 'success');
            this.dispatchEvent(new CustomEvent('quotesaved'));
        } catch (error) {
            this.showToast('Error', error.body?.message || 'Failed to submit for approval', 'error');
        } finally {
            this.isApprovalLoading = false;
        }
    }

    async handleApproveQuote() {
        this.isApprovalLoading = true;
        try {
            await approveQuote({ quoteId: this.quoteId, comments: this.approvalComment });
            this.quote = { ...this.quote, Status__c: 'Approved' };
            await this.loadApprovalHistory(this.quoteId);
            this.closeAllApprovalModals();
            this.showToast('Success', 'Quote approved successfully', 'success');
            this.dispatchEvent(new CustomEvent('quotesaved'));
        } catch (error) {
            this.showToast('Error', error.body?.message || 'Failed to approve quote', 'error');
        } finally {
            this.isApprovalLoading = false;
        }
    }

    async handleRejectQuote() {
        if (!this.approvalComment) {
            this.showToast('Warning', 'Please provide a reason for rejection', 'warning');
            return;
        }
        this.isApprovalLoading = true;
        try {
            await rejectQuote({ quoteId: this.quoteId, comments: this.approvalComment });
            this.quote = { ...this.quote, Status__c: 'Rejected' };
            await this.loadApprovalHistory(this.quoteId);
            this.closeAllApprovalModals();
            this.showToast('Info', 'Quote rejected', 'info');
            this.dispatchEvent(new CustomEvent('quotesaved'));
        } catch (error) {
            this.showToast('Error', error.body?.message || 'Failed to reject quote', 'error');
        } finally {
            this.isApprovalLoading = false;
        }
    }

    async handleRecallQuote() {
        this.isApprovalLoading = true;
        try {
            await recallQuote({ quoteId: this.quoteId, comments: this.approvalComment });
            this.quote = { ...this.quote, Status__c: 'Draft' };
            await this.loadApprovalHistory(this.quoteId);
            this.closeAllApprovalModals();
            this.showToast('Info', 'Submission recalled — quote returned to Draft', 'info');
            this.dispatchEvent(new CustomEvent('quotesaved'));
        } catch (error) {
            this.showToast('Error', error.body?.message || 'Failed to recall submission', 'error');
        } finally {
            this.isApprovalLoading = false;
        }
    }
}