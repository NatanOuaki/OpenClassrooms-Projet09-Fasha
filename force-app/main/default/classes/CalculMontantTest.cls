@isTest
private class CalculMontantTest {

    @isTest
    static void shouldComputeNetAmountForSingleOrder() {
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 1, 50, true);

        Test.startTest();
        TestDataFactory.createOrderItems(orders, entry, 10, 100);
        Test.stopTest();

        Order result = [SELECT TotalAmount, NetAmount__c FROM Order WHERE Id = :orders[0].Id];
        Assert.areEqual(1000, result.TotalAmount, 'TotalAmount should be quantity x unit price');
        Assert.areEqual(950, result.NetAmount__c, 'NetAmount should be TotalAmount - ShipmentCost');
    }

    @isTest
    static void shouldComputeNetAmountForEveryOrderInBulk() {
        // Reproduces the Data Loader scenario: 200 order lines on 200 orders in one transaction
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 200, 20, true);

        Test.startTest();
        TestDataFactory.createOrderItems(orders, entry, 2, 100);
        Test.stopTest();

        for (Order result : [SELECT NetAmount__c FROM Order WHERE Id IN :orders]) {
            Assert.areEqual(180, result.NetAmount__c, 'Every order of the batch should have its NetAmount computed');
        }
    }

    @isTest
    static void shouldHandleMissingShipmentCost() {
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 1, null, true);

        Test.startTest();
        TestDataFactory.createOrderItems(orders, entry, 1, 300);
        Test.stopTest();

        Order result = [SELECT NetAmount__c FROM Order WHERE Id = :orders[0].Id];
        Assert.areEqual(300, result.NetAmount__c, 'A missing ShipmentCost should count as 0');
    }
}
