import { LightningElement } from 'lwc';

export default class AiAssistantScreen extends LightningElement {
    
    actionChips = [
        { label: 'Create a new quote', icon: 'utility:add' },
        { label: 'Walk me through setup', icon: 'utility:flow' },
        { label: 'Clone an existing quote', icon: 'utility:copy' },
        { label: 'Show all accounts', icon: 'utility:company' }
    ];

}
