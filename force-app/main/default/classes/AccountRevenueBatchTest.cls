@IsTest
private class AccountRevenueBatchTest {

    @IsTest
    static void shouldRunBatchWithoutError() {
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(1020);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 1, 0, true);
        TestDataFactory.createOrderItems(orders, entry, 10, 150);

        Test.startTest();
        Id jobId = Database.executeBatch(new AccountRevenueBatch());
        Test.stopTest();

        AsyncApexJob job = [SELECT Status, NumberOfErrors FROM AsyncApexJob WHERE Id = :jobId];
        Assert.areEqual('Completed', job.Status, 'The batch should complete');
        Assert.areEqual(0, job.NumberOfErrors, 'The batch should not raise errors');
    }
}
