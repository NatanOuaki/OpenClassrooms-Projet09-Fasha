// Measures order line insertion and order activation for a given batch size.
// Replace __SIZE__ before running. All the data is rolled back at the end.
Integer batchSize = __SIZE__;
Savepoint savepoint = Database.setSavepoint();

Pricebook2 standardPricebook = [SELECT Id, IsActive FROM Pricebook2 WHERE IsStandard = true LIMIT 1];
if (!standardPricebook.IsActive) {
    standardPricebook.IsActive = true;
    update standardPricebook;
}
Account account = new Account(Name = 'Measure Account', Chiffre_d_affaire__c = 0);
insert account;
Product2 product = new Product2(Name = 'Measure Product', IsActive = true);
insert product;
PricebookEntry entry = new PricebookEntry(
    Pricebook2Id = standardPricebook.Id,
    Product2Id = product.Id,
    UnitPrice = 100,
    IsActive = true
);
insert entry;

List<Order> orders = new List<Order>();
for (Integer i = 0; i < batchSize; i++) {
    orders.add(new Order(
        AccountId = account.Id,
        Pricebook2Id = standardPricebook.Id,
        EffectiveDate = Date.today(),
        Status = 'Draft',
        ShipmentCost__c = 10
    ));
}
insert orders;

List<OrderItem> items = new List<OrderItem>();
for (Order currentOrder : orders) {
    items.add(new OrderItem(OrderId = currentOrder.Id, PricebookEntryId = entry.Id, Quantity = 1, UnitPrice = 100));
}

Integer queriesBefore = Limits.getQueries();
Integer dmlBefore = Limits.getDmlStatements();
Integer cpuBefore = Limits.getCpuTime();
insert items;
System.debug('MEASURE|lines|' + batchSize + '|soql=' + (Limits.getQueries() - queriesBefore)
    + '|dml=' + (Limits.getDmlStatements() - dmlBefore) + '|cpu=' + (Limits.getCpuTime() - cpuBefore));

queriesBefore = Limits.getQueries();
dmlBefore = Limits.getDmlStatements();
cpuBefore = Limits.getCpuTime();
for (Order currentOrder : orders) {
    currentOrder.Status = 'Activated';
}
update orders;
System.debug('MEASURE|activation|' + batchSize + '|soql=' + (Limits.getQueries() - queriesBefore)
    + '|dml=' + (Limits.getDmlStatements() - dmlBefore) + '|cpu=' + (Limits.getCpuTime() - cpuBefore));

Integer correctNetAmounts = [SELECT COUNT() FROM Order WHERE AccountId = :account.Id AND NetAmount__c = 90];
Decimal revenue = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :account.Id].Chiffre_d_affaire__c;
System.debug('MEASURE|result|' + batchSize + '|netAmountCorrect=' + correctNetAmounts + '/' + batchSize
    + '|revenue=' + revenue + '|expectedRevenue=' + (batchSize * 100));

Database.rollback(savepoint);
