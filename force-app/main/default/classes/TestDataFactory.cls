/**
 * Reusable test data builders for Account, Product, PricebookEntry, Order and OrderItem.
 */
@IsTest
public class TestDataFactory {

    public static final String STATUS_DRAFT = 'Draft';
    public static final String STATUS_ACTIVATED = OrderService.STATUS_ACTIVATED;

    public static List<Account> createAccounts(Integer numberOfAccounts, Boolean doInsert) {
        List<Account> accounts = new List<Account>();
        for (Integer i = 0; i < numberOfAccounts; i++) {
            accounts.add(new Account(Name = 'Test Account ' + i));
        }
        if (doInsert) {
            insert accounts;
        }
        return accounts;
    }

    public static PricebookEntry createPricebookEntry(Decimal unitPrice) {
        Product2 product = new Product2(Name = 'Chemise Verte longue XYX', Family = 'Chemise', IsActive = true);
        insert product;

        PricebookEntry entry = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(),
            Product2Id = product.Id,
            UnitPrice = unitPrice,
            IsActive = true
        );
        insert entry;
        return entry;
    }

    public static List<Order> createOrders(Id accountId, Integer numberOfOrders, Decimal shipmentCost, Boolean doInsert) {
        List<Order> orders = new List<Order>();
        for (Integer i = 0; i < numberOfOrders; i++) {
            orders.add(new Order(
                AccountId = accountId,
                Pricebook2Id = Test.getStandardPricebookId(),
                EffectiveDate = Date.today(),
                Status = STATUS_DRAFT,
                ShipmentCost__c = shipmentCost
            ));
        }
        if (doInsert) {
            insert orders;
        }
        return orders;
    }

    public static List<OrderItem> createOrderItems(List<Order> orders, PricebookEntry entry, Integer quantity, Decimal unitPrice) {
        List<OrderItem> items = new List<OrderItem>();
        for (Order currentOrder : orders) {
            items.add(new OrderItem(
                OrderId = currentOrder.Id,
                PricebookEntryId = entry.Id,
                Quantity = quantity,
                UnitPrice = unitPrice
            ));
        }
        insert items;
        return items;
    }

    public static void activateOrders(List<Order> orders) {
        for (Order currentOrder : orders) {
            currentOrder.Status = STATUS_ACTIVATED;
        }
        update orders;
    }
}
