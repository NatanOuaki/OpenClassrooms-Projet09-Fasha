@IsTest
private class AccountOrdersControllerTest {

    @IsTest
    static void shouldReturnSumOfActivatedOrdersOfAccountOnly() {
        List<Account> accounts = TestDataFactory.createAccounts(2, true);
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);

        List<Order> activatedOrders = TestDataFactory.createOrders(accounts[0].Id, 2, 0, true);
        TestDataFactory.createOrderItems(activatedOrders, entry, 1, 300);
        TestDataFactory.activateOrders(activatedOrders);

        List<Order> draftOrders = TestDataFactory.createOrders(accounts[0].Id, 1, 0, true);
        TestDataFactory.createOrderItems(draftOrders, entry, 1, 999);

        List<Order> otherAccountOrders = TestDataFactory.createOrders(accounts[1].Id, 1, 0, true);
        TestDataFactory.createOrderItems(otherAccountOrders, entry, 1, 777);
        TestDataFactory.activateOrders(otherAccountOrders);

        Test.startTest();
        Decimal total = AccountOrdersController.getActivatedOrdersTotal(accounts[0].Id);
        Test.stopTest();

        Assert.areEqual(600, total, 'Only activated orders of the given account should be summed');
    }

    @IsTest
    static void shouldReturnZeroWhenAccountHasNoOrder() {
        Account account = TestDataFactory.createAccounts(1, true)[0];

        Test.startTest();
        Decimal total = AccountOrdersController.getActivatedOrdersTotal(account.Id);
        Test.stopTest();

        Assert.areEqual(0, total, 'An account without orders should return 0');
    }
}
