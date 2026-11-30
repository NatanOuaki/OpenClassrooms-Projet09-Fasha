@IsTest
private class AccountRevenueBatchTest {

    @IsTest
    static void shouldRecomputeRevenueOfAccountsWithActivatedOrders() {
        List<Account> accounts = TestDataFactory.createAccounts(2, true);
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(accounts[0].Id, 3, 0, true);
        TestDataFactory.createOrderItems(orders, entry, 1, 100);
        TestDataFactory.activateOrders(orders);

        // Simulates a migration that left a wrong value on the account
        update new Account(Id = accounts[0].Id, Chiffre_d_affaire__c = 1);

        Test.startTest();
        Database.executeBatch(new AccountRevenueBatch(), AccountRevenueBatch.DEFAULT_CHUNK_SIZE);
        Test.stopTest();

        Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :accounts[0].Id];
        Assert.areEqual(300, result.Chiffre_d_affaire__c, 'Revenue should be the sum of the activated orders');
    }

    @IsTest
    static void shouldSkipAccountsWithoutActivatedOrder() {
        List<Account> accounts = TestDataFactory.createAccounts(2, true);
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> draftOrders = TestDataFactory.createOrders(accounts[0].Id, 1, 0, true);
        TestDataFactory.createOrderItems(draftOrders, entry, 1, 100);

        Test.startTest();
        Id jobId = Database.executeBatch(new AccountRevenueBatch(), AccountRevenueBatch.DEFAULT_CHUNK_SIZE);
        Test.stopTest();

        AsyncApexJob job = [SELECT Status, TotalJobItems FROM AsyncApexJob WHERE Id = :jobId];
        Assert.areEqual('Completed', job.Status, 'The batch should complete');
        Assert.areEqual(0, job.TotalJobItems, 'No chunk should run without activated orders');
    }
}
