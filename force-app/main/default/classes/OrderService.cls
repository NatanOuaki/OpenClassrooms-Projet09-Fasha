/**
 * Business rules applied to orders.
 */
public with sharing class OrderService {

    public static final String STATUS_ACTIVATED = 'Activated';

    /**
     * Sets NetAmount__c = TotalAmount - ShipmentCost__c. The caller saves the records.
     */
    public static void computeNetAmounts(List<Order> orders) {
        for (Order currentOrder : orders) {
            currentOrder.NetAmount__c = zeroIfNull(currentOrder.TotalAmount) - zeroIfNull(currentOrder.ShipmentCost__c);
        }
    }

    /**
     * Returns the accounts whose orders moved to or from the 'Activated' status.
     */
    public static Set<Id> getAccountIdsWithActivationChange(List<Order> orders, Map<Id, Order> previousOrders) {
        Set<Id> accountIds = new Set<Id>();
        for (Order currentOrder : orders) {
            if (currentOrder.AccountId != null && hasActivationChanged(currentOrder, previousOrders.get(currentOrder.Id))) {
                accountIds.add(currentOrder.AccountId);
            }
        }
        return accountIds;
    }

    private static Boolean hasActivationChanged(Order currentOrder, Order previousOrder) {
        return (currentOrder.Status == STATUS_ACTIVATED) != (previousOrder.Status == STATUS_ACTIVATED);
    }

    private static Decimal zeroIfNull(Decimal value) {
        return value == null ? 0 : value;
    }
}
