import { LightningElement, api, wire } from 'lwc';
import getActivatedOrdersTotal from '@salesforce/apex/AccountOrdersController.getActivatedOrdersTotal';

export default class AccountOrdersTotal extends LightningElement {
    @api recordId;
    ordersTotal;
    error;

    @wire(getActivatedOrdersTotal, { accountId: '$recordId' })
    wiredOrdersTotal({ data, error }) {
        if (data !== undefined) {
            this.ordersTotal = data;
            this.error = undefined;
        } else if (error) {
            this.ordersTotal = undefined;
            this.error = error;
        }
    }

    get hasOrdersTotal() {
        return this.ordersTotal > 0;
    }
}
