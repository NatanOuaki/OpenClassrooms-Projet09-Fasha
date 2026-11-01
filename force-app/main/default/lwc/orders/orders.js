import { LightningElement, api, wire } from 'lwc';
import getSumOrdersByAccount from '@salesforce/apex/MyTeamOrdersController.getSumOrdersByAccount';

export default class Orders extends LightningElement {
    @api recordId;
    sumOrdersOfCurrentAccount;
    error;

    @wire(getSumOrdersByAccount, { accountId: '$recordId' })
    wiredSumOrders({ data, error }) {
        if (data !== undefined) {
            this.sumOrdersOfCurrentAccount = data;
            this.error = undefined;
        } else if (error) {
            this.sumOrdersOfCurrentAccount = undefined;
            this.error = error;
        }
    }

    get hasOrders() {
        return this.sumOrdersOfCurrentAccount > 0;
    }
}
