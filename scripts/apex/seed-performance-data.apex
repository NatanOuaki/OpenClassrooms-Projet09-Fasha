// Creates the measurement data set: 500 accounts, 100 of them with 5 activated orders.
// The data stays in the org so that the batch measurements can use it.
Integer accountCount = 500;
Integer accountsWithOrders = 100;
Integer ordersPerAccount = 5;

Pricebook2 standardPricebook = [SELECT Id, IsActive FROM Pricebook2 WHERE IsStandard = true LIMIT 1];
if (!standardPricebook.IsActive) {
    standardPricebook.IsActive = true;
    update standardPricebook;
}
Product2 product = new Product2(Name = 'Perf Product', IsActive = true);
insert product;
PricebookEntry entry = new PricebookEntry(
    Pricebook2Id = standardPricebook.Id, Product2Id = product.Id, UnitPrice = 100, IsActive = true
);
insert entry;

List<Account> accounts = new List<Account>();
for (Integer i = 0; i < accountCount; i++) {
    accounts.add(new Account(Name = 'Perf Account ' + i));
}
insert accounts;

List<Order> orders = new List<Order>();
for (Integer i = 0; i < accountsWithOrders; i++) {
    for (Integer j = 0; j < ordersPerAccount; j++) {
        orders.add(new Order(
            AccountId = accounts[i].Id,
            Pricebook2Id = standardPricebook.Id,
            EffectiveDate = Date.today(),
            Status = 'Draft',
            ShipmentCost__c = 10
        ));
    }
}
insert orders;

List<OrderItem> items = new List<OrderItem>();
for (Order currentOrder : orders) {
    items.add(new OrderItem(OrderId = currentOrder.Id, PricebookEntryId = entry.Id, Quantity = 1, UnitPrice = 100));
}
insert items;

for (Order currentOrder : orders) {
    currentOrder.Status = 'Activated';
}
update orders;
System.debug('MEASURE|seed|accounts=' + accounts.size() + '|orders=' + orders.size());
