@IsTest
private class OrderTriggerHandlerTest {

    @IsTest
    static void shouldUpdateRevenueWhenOrderIsActivated() {
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 1, 0, true);
        TestDataFactory.createOrderItems(orders, entry, 10, 150);

        Test.startTest();
        TestDataFactory.activateOrders(orders);
        Test.stopTest();

        Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :account.Id];
        Assert.areEqual(1500, result.Chiffre_d_affaire__c, 'Revenue should equal the activated order amount');
    }

    @IsTest
    static void shouldNotChangeRevenueForDraftOrders() {
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 1, 0, true);

        Test.startTest();
        TestDataFactory.createOrderItems(orders, entry, 10, 150);
        Test.stopTest();

        Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :account.Id];
        Assert.isNull(result.Chiffre_d_affaire__c, 'Draft orders must not count in revenue');
    }

    @IsTest
    static void shouldNotCountActivatedOrderTwiceOnLaterUpdate() {
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 1, 0, true);
        TestDataFactory.createOrderItems(orders, entry, 1, 500);
        TestDataFactory.activateOrders(orders);

        Test.startTest();
        orders[0].Description = 'Updated after activation';
        update orders;
        Test.stopTest();

        Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :account.Id];
        Assert.areEqual(500, result.Chiffre_d_affaire__c, 'A later update must not add the amount again');
    }

    @IsTest
    static void shouldHandleAccountWithMoreThan100Orders() {
        // Former bug: SOQL + DML inside the loop exceeded governor limits above 100 orders
        Account account = TestDataFactory.createAccounts(1, true)[0];
        PricebookEntry entry = TestDataFactory.createPricebookEntry(100);
        List<Order> orders = TestDataFactory.createOrders(account.Id, 150, 0, true);
        TestDataFactory.createOrderItems(orders, entry, 1, 100);

        Test.startTest();
        TestDataFactory.activateOrders(orders);
        Test.stopTest();

        Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :account.Id];
        Assert.areEqual(15000, result.Chiffre_d_affaire__c, 'Revenue should sum the 150 activated orders');
    }
}
