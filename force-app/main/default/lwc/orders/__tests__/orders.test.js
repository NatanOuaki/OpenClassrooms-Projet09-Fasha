import { createElement } from 'lwc';
import Orders from 'c/orders';
import getSumOrdersByAccount from '@salesforce/apex/MyTeamOrdersController.getSumOrdersByAccount';

jest.mock(
    '@salesforce/apex/MyTeamOrdersController.getSumOrdersByAccount',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

function createComponent() {
    const element = createElement('c-orders', { is: Orders });
    element.recordId = '001000000000001AAA';
    document.body.appendChild(element);
    return element;
}

describe('c-orders', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('displays the total when the account has orders', async () => {
        const element = createComponent();
        getSumOrdersByAccount.emit(1354390);
        await Promise.resolve();

        const success = element.shadowRoot.querySelector('.slds-theme_success');
        expect(success).not.toBeNull();
        expect(success.textContent).toBe('Total des Commandes : 1354390');
        expect(element.shadowRoot.querySelector('.slds-theme_error')).toBeNull();
    });

    it('displays an error when the total is 0', async () => {
        const element = createComponent();
        getSumOrdersByAccount.emit(0);
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.slds-theme_error')).not.toBeNull();
        expect(element.shadowRoot.querySelector('.slds-theme_success')).toBeNull();
    });

    it('displays an error when the Apex call fails', async () => {
        const element = createComponent();
        getSumOrdersByAccount.error();
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.slds-theme_error')).not.toBeNull();
        expect(element.shadowRoot.querySelector('.slds-theme_success')).toBeNull();
    });
});
