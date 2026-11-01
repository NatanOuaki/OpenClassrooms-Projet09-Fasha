@IsTest
private class AccountRevenueServiceTest {

    @IsTest
    static void shouldDoNothingWithoutAccounts() {
        Test.startTest();
        AccountRevenueService.updateRevenue(new Set<Id>());
        Integer dmlStatements = Limits.getDmlStatements();
        Test.stopTest();

        Assert.areEqual(0, dmlStatements, 'No account means no update');
    }

    @IsTest
    static void shouldResetRevenueWhenAccountHasNoActivatedOrder() {
        Account account = TestDataFactory.createAccounts(1, false)[0];
        account.Chiffre_d_affaire__c = 500;
        insert account;

        Test.startTest();
        AccountRevenueService.updateRevenue(new Set<Id>{ account.Id });
        Test.stopTest();

        Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :account.Id];
        Assert.areEqual(0, result.Chiffre_d_affaire__c, 'Revenue should be 0 without activated orders');
    }

    @IsTest
    static void shouldIgnoreProductPriceChanges() {
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 1, 0, true);
        TestDataFactory.createOrderItems(orders, entry, 2, 100);
        TestDataFactory.activateOrders(orders);

        Test.startTest();
        entry.UnitPrice = 999;
        update entry;
        AccountRevenueService.updateRevenue(new Set<Id>{ account.Id });
        Test.stopTest();

        Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :account.Id];
        Assert.areEqual(200, result.Chiffre_d_affaire__c, 'A product price change must not affect revenue');
    }
}
